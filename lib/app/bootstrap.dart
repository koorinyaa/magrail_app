import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:magrail_app/core/analytics/app_activity_reporter.dart';
import 'package:magrail_app/core/auth/bangumi_mirror_repository.dart';
import 'package:magrail_app/core/auth/tinygrail_auth_repository.dart';
import 'package:magrail_app/core/auth/tinygrail_site_config.dart';
import 'package:magrail_app/core/network/api_client.dart';
import 'package:magrail_app/core/storage/app_preferences.dart';
import 'package:magrail_app/core/storage/secure_storage.dart';
import 'package:magrail_app/core/update/app_update_controller.dart';
import 'package:magrail_app/core/update/app_update_repository.dart';
import 'package:magrail_app/core/utils/tinygrail_asset_urls.dart';
import 'package:magrail_app/features/bot/repository/bot_repository.dart';
import 'package:magrail_app/features/chara/auction/repository/auction_repository.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_repository.dart';
import 'package:magrail_app/features/chara/detail/repository/character_detail_history_repository.dart';
import 'package:magrail_app/features/chara/rank/repository/character_rank_repository.dart';
import 'package:magrail_app/features/chara/trade_history/repository/character_trade_history_repository.dart';
import 'package:magrail_app/features/chara/tower/repository/tower_repository.dart';
import 'package:magrail_app/features/chara/top_week/repository/top_week_repository.dart';
import 'package:magrail_app/features/ico/repository/ico_character_repository.dart';
import 'package:magrail_app/features/ico/repository/st_character_repository.dart';
import 'package:magrail_app/features/oos/repository/tinygrail_oos_repository.dart';
import 'package:magrail_app/features/ranking/repository/ranking_repository.dart';
import 'package:magrail_app/features/duel/repository/duel_repository.dart';
import 'package:magrail_app/features/temple/repository/temple_asset_magic_repository.dart';
import 'package:magrail_app/features/temple/repository/temple_repository.dart';
import 'package:magrail_app/features/user/repository/user_repository.dart';
import 'package:magrail_app/features/user/assets/controller/user_asset_snapshot_coordinator.dart';
import 'package:magrail_app/features/user/assets/repository/user_asset_snapshot_database.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

/// 应用依赖集合
class AppDependencies {
  /// 创建应用依赖集合
  ///
  /// [apiClient] Tinygrail API 客户端
  /// [authRepository] Tinygrail 授权仓库
  /// [preferences] 本地偏好设置
  /// [mirrorRepository] 默认镜像配置缓存与更新仓库
  /// [updateController] 应用更新控制器
  /// [secureStorage] 安全存储
  /// [activityReporter] 应用活跃状态上报器
  /// [repositories] 业务仓库集合
  /// [userAssetSnapshotCoordinator] 用户资产快照全局协调器
  AppDependencies({
    required this.apiClient,
    required this.authRepository,
    required this.preferences,
    required this.mirrorRepository,
    required this.updateController,
    required this.secureStorage,
    required this.activityReporter,
    required this.repositories,
    required this.userAssetSnapshotCoordinator,
  });

  /// Tinygrail API 客户端
  final ApiClient apiClient;

  /// Tinygrail 授权仓库
  final TinygrailAuthRepository authRepository;

  /// 本地偏好设置
  final AppPreferences preferences;

  /// 默认镜像配置缓存与更新仓库
  final BangumiMirrorRepository mirrorRepository;

  /// 应用更新控制器
  final AppUpdateController updateController;

  /// 安全存储
  final SecureStorage secureStorage;

  /// 应用活跃状态上报器
  final AppActivityReporter activityReporter;

  /// 业务仓库集合
  final AppRepositories repositories;

  /// 用户资产快照全局协调器
  final UserAssetSnapshotCoordinator userAssetSnapshotCoordinator;
}

/// 应用业务仓库集合
class AppRepositories {
  /// 创建应用业务仓库集合
  ///
  /// [apiClient] Tinygrail API 客户端
  /// [dio] Dio 客户端
  /// [authRepository] Tinygrail 授权仓库
  /// [preferences] 本地偏好设置
  /// [activityReporter] 应用活跃状态上报器
  factory AppRepositories({
    required ApiClient apiClient,
    required Dio dio,
    required TinygrailAuthRepository authRepository,
    required AppPreferences preferences,
    required AppActivityReporter activityReporter,
  }) {
    final auctionRepository = AuctionRepository(apiClient: apiClient);

    final botRepository = BotRepository();
    return AppRepositories._(
      topWeek: TopWeekRepository(apiClient: apiClient),
      ranking: RankingRepository(
        apiClient: apiClient,
        preferences: preferences,
      ),
      characterRank: CharacterRankRepository(apiClient: apiClient),
      characterDetail: CharacterDetailRepository(
        apiClient: apiClient,
        botRepository: botRepository,
      ),
      characterDetailHistory: CharacterDetailHistoryRepository(
        preferences: preferences,
      ),
      characterTradeHistory: CharacterTradeHistoryRepository(
        apiClient: apiClient,
      ),
      tower: TowerRepository(
        apiClient: apiClient,
        botRepository: botRepository,
      ),
      icoCharacter: IcoCharacterRepository(apiClient: apiClient),
      stCharacter: StCharacterRepository(apiClient: apiClient),
      temple: TempleRepository(apiClient: apiClient),
      templeAssetMagic: TempleAssetMagicRepository(apiClient: apiClient),
      oos: TinygrailOosRepository(apiClient: apiClient, dio: dio),
      auction: auctionRepository,
      duel: DuelRepository(apiClient),
      bot: botRepository,
      user: UserRepository(
        apiClient: apiClient,
        authRepository: authRepository,
        preferences: preferences,
        auctionRepository: auctionRepository,
        botRepository: botRepository,
        activityReporter: activityReporter,
      ),
    );
  }

  /// 创建应用业务仓库集合实例
  ///
  /// [topWeek] 每周萌王仓库
  /// [characterDetail] 角色详情仓库
  /// [characterDetailHistory] 页面共用的角色浏览历史仓库
  /// [characterTradeHistory] 角色交易记录仓库
  /// [tower] 通天塔仓库
  /// [temple] 圣殿仓库
  /// [templeAssetMagic] 圣殿资产魔法道具仓库
  /// [oos] Tinygrail OOS 仓库
  /// [auction] 拍卖仓库
  /// [duel] 圣殿对战仓库
  /// [bot] MagrailBot 仓库
  /// [user] 用户仓库
  /// [ranking] 排行榜仓库
  /// [characterRank] 角色排序仓库
  /// [icoCharacter] ICO 角色仓库
  /// [stCharacter] ST 角色仓库
  const AppRepositories._({
    required this.topWeek,
    required this.ranking,
    required this.characterRank,
    required this.characterDetail,
    required this.characterDetailHistory,
    required this.characterTradeHistory,
    required this.tower,
    required this.icoCharacter,
    required this.stCharacter,
    required this.temple,
    required this.templeAssetMagic,
    required this.oos,
    required this.auction,
    required this.duel,
    required this.bot,
    required this.user,
  });

  /// 每周萌王仓库
  final TopWeekRepository topWeek;

  /// 排行榜仓库
  final RankingRepository ranking;

  /// 角色排序仓库
  final CharacterRankRepository characterRank;

  /// 角色详情仓库
  final CharacterDetailRepository characterDetail;

  /// 页面共用的角色浏览历史仓库
  final CharacterDetailHistoryRepository characterDetailHistory;

  /// 角色交易记录仓库
  final CharacterTradeHistoryRepository characterTradeHistory;

  /// 通天塔仓库
  final TowerRepository tower;

  /// ICO 角色仓库
  final IcoCharacterRepository icoCharacter;

  /// ST 角色仓库
  final StCharacterRepository stCharacter;

  /// 圣殿仓库
  final TempleRepository temple;

  /// 圣殿资产魔法道具仓库
  final TempleAssetMagicRepository templeAssetMagic;

  /// Tinygrail OOS 仓库
  final TinygrailOosRepository oos;

  /// 拍卖仓库
  final AuctionRepository auction;

  /// 圣殿对战仓库
  final DuelRepository duel;

  /// MagrailBot 仓库
  final BotRepository bot;

  /// 用户仓库
  final UserRepository user;
}

/// 初始化应用依赖
Future<AppDependencies> bootstrap() async {
  final supportDirectory = await getApplicationSupportDirectory();
  final cookieJar = PersistCookieJar(
    storage: FileStorage('${supportDirectory.path}/cookies'),
  );

  final dio = Dio(
    BaseOptions(
      baseUrl: TinygrailSiteConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 120),
      responseType: ResponseType.json,
    ),
  );

  final secureStorage = const SecureStorage(FlutterSecureStorage());
  final preferences = AppPreferences(
    await SharedPreferences.getInstance(),
    botAuthorizationFile: File('${supportDirectory.path}/bot_authorization'),
  );
  final mirrorRepository = BangumiMirrorRepository(
    preferences: preferences,
    cacheFile: File('${supportDirectory.path}/bangumi_mirror.json'),
  );
  await mirrorRepository.loadCache();
  // 设置页与后台更新共用一个生效出口，仅采用已保存的镜像选择
  preferences.addListener(() {
    TinygrailAssetUrls.configureBangumiMirror(
      useMirror: preferences.useBangumiMirror,
      mirrorHost: preferences.effectiveBangumiMirrorHost,
    );
  });
  // 统计客户端不复用 Tinygrail Dio，避免向独立域名附带业务会话 Cookie
  final activityReporter = AppActivityReporter(
    dio: Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 3),
        sendTimeout: const Duration(seconds: 3),
        receiveTimeout: const Duration(seconds: 3),
        responseType: ResponseType.plain,
      ),
    ),
    secureStorage: secureStorage,
    preferences: preferences,
  );
  // 启动时同步 Bangumi 镜像偏好，供静态资源地址工具使用
  TinygrailAssetUrls.configureBangumiMirror(
    useMirror: preferences.useBangumiMirror,
    mirrorHost: preferences.effectiveBangumiMirrorHost,
  );

  // 认证仓库统一装配 Cookie 优先与 token 回退，避免同时发送两种凭据
  final authRepository = TinygrailAuthRepository(
    dio: dio,
    cookieJar: cookieJar,
    secureStorage: secureStorage,
    sessionInstanceFile: File('${supportDirectory.path}/tinygrail_session_id'),
  );
  try {
    // 首次确认本地会话，避免排队中的公开请求被无凭据的初次检查作废
    await authRepository.hasSession();
  } catch (_) {
    // 登录凭据读取失败由页面会话检查处理，保留应用启动流程
  }
  final apiClient = ApiClient(
    dio,
    readSessionGeneration: authRepository.captureSessionGeneration,
  );
  final updateController = AppUpdateController(
    repository: AppUpdateRepository(
      dio: Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
          responseType: ResponseType.json,
        ),
      ),
    ),
    preferences: preferences,
  );

  final repositories = AppRepositories(
    apiClient: apiClient,
    dio: dio,
    authRepository: authRepository,
    preferences: preferences,
    activityReporter: activityReporter,
  );
  final temporaryDirectory = await getTemporaryDirectory();
  final separator = Platform.pathSeparator;
  final temporarySnapshotPath =
      '${temporaryDirectory.path}${separator}user_assets_ephemeral.sqlite';
  try {
    // 由 sqflite 协调单实例连接并清理附属文件，避免连接指向已删除的数据库
    await sqflite.deleteDatabase(temporarySnapshotPath);
  } catch (_) {
    // 临时快照清理失败时仍由 SQLite 在后续 LRU 淘汰中删除用户数据
  }
  final userAssetSnapshotCoordinator = UserAssetSnapshotCoordinator(
    userRepository: repositories.user,
    persistentDatabase: UserAssetSnapshotDatabase(),
    temporaryDatabase: UserAssetSnapshotDatabase(
      databasePath: temporarySnapshotPath,
      cacheLifetime: otherUserAssetSnapshotLifetime,
    ),
  );

  return AppDependencies(
    mirrorRepository: mirrorRepository,
    apiClient: apiClient,
    authRepository: authRepository,
    preferences: preferences,
    updateController: updateController,
    secureStorage: secureStorage,
    activityReporter: activityReporter,
    repositories: repositories,
    userAssetSnapshotCoordinator: userAssetSnapshotCoordinator,
  );
}
