import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/core/utils/tinygrail_formatters.dart';

const _characterDetailRouteName = 'characterDetail';

/// 打开角色详情页
///
/// [context] 当前组件树上下文
/// [characterId] 角色 ID
/// [name] 角色名称
/// [avatarUrl] 角色头像地址
/// [avatarHeroTag] 入口头像转场标识
/// [replaceCurrent] 仅用于顶部历史切换，保留当前页面及其返回路径
void openCharacterDetail(
  BuildContext context, {
  required int characterId,
  String? name,
  String? avatarUrl,
  String? avatarHeroTag,
  bool replaceCurrent = false,
}) {
  final resolvedName = TinygrailFormatters.decodeHtmlEntities(
    name ?? '',
  ).trim();
  final trimmedAvatarUrl = avatarUrl?.trim();
  final resolvedAvatarUrl = trimmedAvatarUrl == null || trimmedAvatarUrl.isEmpty
      ? ''
      : TinygrailAssetUrls.normalizeAvatar(trimmedAvatarUrl);
  final resolvedAvatarHeroTag = avatarHeroTag?.trim() ?? '';
  final queryParameters = {
    'characterId': characterId.toString(),
    if (resolvedName.isNotEmpty) 'name': resolvedName,
    if (resolvedAvatarUrl.isNotEmpty) 'avatarUrl': resolvedAvatarUrl,
    if (resolvedAvatarUrl.isNotEmpty && resolvedAvatarHeroTag.isNotEmpty)
      'avatarHeroTag': resolvedAvatarHeroTag,
  };
  // 历史切换保留当前页面 Key，其他入口正常入栈以保留返回路径
  if (replaceCurrent) {
    context.replaceNamed(
      _characterDetailRouteName,
      queryParameters: queryParameters,
    );
    return;
  }

  context.pushNamed(
    _characterDetailRouteName,
    queryParameters: queryParameters,
  );
}
