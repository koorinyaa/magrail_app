part of 'tinygrail_auth_repository.dart';

/// 绑定请求会话并处理 Tinygrail API 的 Cookie 和令牌鉴权
extension _TinygrailAuthInterceptors on TinygrailAuthRepository {
  /// 判断请求是否发往可附加凭据的 Tinygrail API
  ///
  /// [uri] 当前请求地址
  bool _isTinygrailApi(Uri uri) {
    return uri.scheme == 'https' &&
        uri.host == TinygrailSiteConfig.siteUri.host &&
        uri.port == 443 &&
        uri.userInfo.isEmpty &&
        uri.path.startsWith('/api/') &&
        uri.path != '/api/account/callback' &&
        uri.path != '/api/account/callback/';
  }

  /// 读取 Cookie 后选择单一鉴权凭据，并检查请求所属会话
  ///
  /// [options] 当前请求配置
  /// [handler] Dio 请求拦截处理器
  void _attachCredentials(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers.removeWhere(
      (key, _) => key.toLowerCase() == 'x-access-token',
    );
    if (!_isTinygrailApi(options.uri)) {
      handler.next(options);
      return;
    }
    final generation = options.extra.putIfAbsent(
      TinygrailAuthRepository.requestGenerationExtraKey,
      () => _sessionGeneration,
    );
    try {
      // 按 CookieManager 的规则加载对应路径的 Cookie
      options.headers[HttpHeaders.cookieHeader] = await _cookieManager
          .loadCookies(options);
      final cookieHeader = options.headers[HttpHeaders.cookieHeader] as String?;
      const identityCookieName = TinygrailAuthRepository._identityCookieName;
      const identityCookiePrefix = '$identityCookieName=';
      final hasIdentityCookie =
          cookieHeader?.split(';').any((value) {
            final cookie = value.trim();
            return cookie.startsWith(identityCookiePrefix) &&
                cookie.length > identityCookiePrefix.length;
          }) ??
          false;
      if (!_cookieRejected &&
          hasIdentityCookie &&
          options.extra[TinygrailAuthRepository._tokenRetryKey] != true) {
        options.extra[TinygrailAuthRepository._requestModeKey] = 'cookie';
      } else {
        // 改用访问令牌时清除本次请求的 Cookie 头，保留 CookieJar 中的凭据
        options.headers.removeWhere(
          (key, _) => key.toLowerCase() == HttpHeaders.cookieHeader,
        );
        await _loadAccessToken();
        options.extra[TinygrailAuthRepository._requestModeKey] = 'none';
        if (_accessToken != null && !_tokenRejected) {
          options.headers['x-access-token'] = _accessToken;
          options.extra[TinygrailAuthRepository._requestModeKey] = 'token';
        }
      }
      if (generation != _sessionGeneration || _credentialsBlocked) {
        throw const ApiException(
          message: '授权状态已变更，请重试',
          kind: ApiExceptionKind.sessionChanged,
        );
      }
      // API 重定向交由调用方视为异常，防止自定义凭据头被转交其他地址
      options.followRedirects = false;
      handler.next(options);
    } catch (error) {
      handler.reject(
        DioException(
          requestOptions: options,
          error: error is ApiException
              ? error
              : const ApiException(message: '读取授权凭据失败'),
        ),
      );
    }
  }

  /// 核对响应所属会话，在凭据队列中串行保存 Cookie
  ///
  /// [response] 可能携带 Set-Cookie 的 Tinygrail API 响应
  Future<void> _saveResponseCookies(Response<dynamic> response) async {
    final options = response.requestOptions;
    if (!_isTinygrailApi(options.uri)) return;
    await _enqueueCredentialWrite(() async {
      if (options.extra[TinygrailAuthRepository.requestGenerationExtraKey] !=
              _sessionGeneration ||
          _credentialsBlocked) {
        throw const ApiException(
          message: '授权状态已变更，请重试',
          kind: ApiExceptionKind.sessionChanged,
        );
      }
      await _cookieManager.saveCookies(response);
    });
  }

  /// 识别 HTTP 401 或当前用户资产接口返回的未授权结果
  ///
  /// [response] 服务端响应
  bool _isAuthFailure(Response<dynamic> response) {
    if (response.statusCode == 401) return true;
    final data = response.data;
    return response.requestOptions.uri.path == '/api/chara/user/assets' &&
        data is Map &&
        data['State'] == 1 &&
        data['Message'] == '此用户暂无资产信息。' &&
        data['Value'] == null;
  }

  /// 记录被拒的凭据，在请求允许时改用访问令牌重发一次
  ///
  /// [options] 首次请求配置
  Future<Response<dynamic>?> _retryWithToken(RequestOptions options) async {
    if (options.extra[TinygrailAuthRepository.requestGenerationExtraKey] !=
            _sessionGeneration ||
        _credentialsBlocked ||
        !_isTinygrailApi(options.uri)) {
      return null;
    }
    if (options.extra[TinygrailAuthRepository._requestModeKey] == 'token') {
      _tokenRejected = true;
      return null;
    }
    if (options.extra[TinygrailAuthRepository._requestModeKey] != 'cookie' ||
        options.extra[TinygrailAuthRepository._tokenRetryKey] == true) {
      return null;
    }
    _cookieRejected = true;
    // 即使禁止重发本次请求，后续请求也要跳过已被拒绝的 Cookie
    if (options.extra[TinygrailAuthRepository.disableAuthRetryExtraKey] ==
        true) {
      return null;
    }
    await _loadAccessToken();
    if (options.extra[TinygrailAuthRepository.requestGenerationExtraKey] !=
            _sessionGeneration ||
        _credentialsBlocked ||
        _accessToken == null ||
        _tokenRejected) {
      return null;
    }
    final headers = Map<String, dynamic>.from(options.headers)
      ..removeWhere(
        (key, _) =>
            key.toLowerCase() == HttpHeaders.cookieHeader ||
            key.toLowerCase() == 'x-access-token',
      );
    // 复用请求体、取消令牌和会话标记，不重新占用共享客户端的并发名额
    return _dio.fetch<dynamic>(
      options.copyWith(
        headers: headers,
        extra: {...options.extra, TinygrailAuthRepository._tokenRetryKey: true},
      ),
    );
  }

  /// 保存响应 Cookie，并在业务结果明确未授权时尝试改用访问令牌
  ///
  /// [response] 当前响应
  /// [handler] Dio 响应拦截处理器
  void _handleAuthResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    try {
      await _saveResponseCookies(response);
      final retry = _isAuthFailure(response)
          ? await _retryWithToken(response.requestOptions)
          : null;
      handler.next(retry ?? response);
    } on DioException catch (error) {
      handler.reject(error);
    } catch (error) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          error: error is ApiException
              ? error
              : const ApiException(message: '保存授权状态失败'),
        ),
      );
    }
  }

  /// 保存异常响应中的 Cookie，仅在 HTTP 401 时尝试改用访问令牌
  ///
  /// [error] 当前请求异常
  /// [handler] Dio 异常拦截处理器
  void _handleAuthError(
    DioException error,
    ErrorInterceptorHandler handler,
  ) async {
    try {
      if (error.response case final response?) {
        await _saveResponseCookies(response);
      }
      if (error.response?.statusCode != 401) {
        handler.next(error);
        return;
      }
      final retry = await _retryWithToken(error.requestOptions);
      if (retry == null) {
        handler.next(error);
      } else {
        handler.resolve(retry);
      }
    } on DioException catch (retryError) {
      handler.next(retryError);
    } catch (failure) {
      handler.next(
        DioException(
          requestOptions: error.requestOptions,
          error: failure is ApiException
              ? failure
              : const ApiException(message: '恢复授权状态失败'),
        ),
      );
    }
  }
}
