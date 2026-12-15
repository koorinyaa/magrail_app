part 'bot_duel_record_result.dart';
part 'bot_record_results.dart';

/// 任务记录的执行结果
enum BotRecordStatus {
  /// 明确成功
  succeeded('成功'),

  /// 部分完成且保留已确认结果
  partial('部分完成'),

  /// 明确失败
  failed('未完成'),

  /// 本次未执行
  skipped('未执行'),

  /// 已发送但结果未确认
  unknown('结果未知');

  /// 创建结果状态
  ///
  /// [label] 记录中的状态名称
  const BotRecordStatus(this.label);

  /// 记录中的状态名称
  final String label;

  /// 结果筛选选项的名称
  String get filterLabel => switch (this) {
    partial => '部分成功',
    failed => '失败',
    skipped => '跳过',
    _ => label,
  };

  /// 解析已知执行结果
  ///
  /// [value] 接口状态值
  static BotRecordStatus parse(Object? value) =>
      values.firstWhere((status) => status.name == value, orElse: _invalid);
}

/// 操作日志按任务类型筛选时的名称
const botRecordTaskLabels = {
  'rewards': '签到与奖励',
  'daily': '签到',
  'bonus': '每周分红',
  'scratch': '圣殿对战',
  'ico': 'ICO',
  'chaos': '混沌魔方',
  'guidepost': '虚空道标',
  'fisheye': '鲤鱼之眼',
  'stardust': '星光碎片',
  'buildTemple': '自动建塔',
};

/// 独立于运行设备时区的北京时间日期与时分秒格式
///
/// [time] 待格式化的时间点
/// [dateOnly] 是否只返回日期
String formatBotRecordTime(DateTime time, {bool dateOnly = false}) {
  final beijing = time.toUtc().add(const Duration(hours: 8));
  final iso = beijing.toIso8601String();
  return dateOnly ? iso.substring(0, 10) : iso.substring(11, 19);
}

/// 单条托管记录
final class BotRecord {
  /// 创建托管记录
  ///
  /// [id] 记录编号
  /// [date] 记录建立时间
  /// [label] 配置、历史或任务类别标题
  /// [task] 结构化任务标识
  /// [status] 结构化任务状态
  /// [reason] 服务器给出的状态原因
  /// [message] 配置保存或历史文本
  /// [result] 可展示的结构化执行结果
  /// [failures] 按操作序号索引的失败原因
  /// [diagnostic] 服务端提供的任务诊断，可为空
  const BotRecord._({
    required this.id,
    required this.date,
    required this.label,
    this.task,
    this.status,
    this.reason,
    this.message,
    this.result,
    this.failures = const {},
    this.diagnostic,
  });

  /// 解析单条记录并核对账户
  ///
  /// [value] 接口记录对象
  /// [userId] 发起查询时已核验的数字账户
  factory BotRecord.fromJson(Object? value, {required int userId}) {
    final map = _object(value);
    if (map['userId'] is! int || map['userId'] != userId) _invalid();
    final id = _id(map['id']);
    final date = DateTime.tryParse(_text(map['date']));
    if (date == null || date.year < 2) _invalid();
    switch (map['kind']) {
      case 'config':
      case 'legacy':
        final label = switch (map['kind']) {
          'config' => '配置保存',
          _ when map['logType'] == 7 => '领取签到奖励',
          _ when map['logType'] == 8 => '每周分红',
          _ => '历史记录',
        };
        return BotRecord._(
          id: id,
          date: date,
          label: label,
          message: _optionalText(map['message']),
        );
      case 'task':
        final task = _text(map['task']);
        final result = BotRecordResult.fromJson(map['result']);
        return BotRecord._(
          id: id,
          date: date,
          label: switch (task) {
            'daily' => '领取签到奖励',
            'ico' => 'ICO 投资',
            'scratch' when result is BotUseResult => '环保刮刮乐',
            _ => botRecordTaskLabels[task] ?? '托管任务',
          },
          task: task,
          status: BotRecordStatus.parse(map['status']),
          reason: _optionalText(map['reason']),
          result: result,
          failures: {
            for (final item in _objects(map['failures'] ?? const []))
              _wholeNumber(item['ordinal']): _text(item['message']),
          },
          diagnostic: _taskDiagnostic(map['diagnostic']),
        );
      default:
        _invalid();
    }
  }

  /// 记录编号
  final String id;

  /// 记录建立时间
  final DateTime date;

  /// 配置、历史或任务类别标题
  final String label;

  /// 结构化任务标识
  final String? task;

  /// 结构化任务状态，历史文本不推断状态
  final BotRecordStatus? status;

  /// 服务器给出的状态原因
  final String? reason;

  /// 配置保存或历史文本
  final String? message;

  /// 可展示的结构化执行结果
  final BotRecordResult? result;

  /// 按操作序号索引的失败原因
  final Map<int, String> failures;

  /// 服务端提供的任务诊断，可为空
  final BotTaskDiagnostic? diagnostic;
}

/// 服务端记录的操作阶段、原因、业务说明和发送状态
typedef BotTaskDiagnostic = ({
  String stage,
  String reason,
  String message,
  String dispatch,
});

/// 读取可展示的任务诊断
///
/// [value] 任务记录中的诊断对象，可为空
BotTaskDiagnostic? _taskDiagnostic(Object? value) {
  if (value == null) return null;
  final data = _object(value);
  return (
    stage: _text(data['stage']),
    reason: _text(data['reason']),
    message: _text(data['message']).trim(),
    dispatch: _text(data['dispatch']),
  );
}

/// 一页已核验的托管记录及分页范围
final class BotRecordsPage {
  /// 创建一页托管记录
  ///
  /// [items] 当前页记录
  /// [page] 当前页码
  /// [totalPages] 总页数，空结果为零
  /// [snapshot] 服务器返回的记录编号上界
  const BotRecordsPage._(this.items, this.page, this.totalPages, this.snapshot);

  /// 解析分页响应并核对请求范围和账户
  ///
  /// [json] 分页响应对象
  /// [userId] 发起请求时已核验的数字账户
  /// [requestedPage] 请求页码
  /// [expectedSnapshot] 翻页沿用的分页范围
  factory BotRecordsPage.fromJson(
    Map<String, Object?> json, {
    required int userId,
    required int requestedPage,
    String? expectedSnapshot,
  }) {
    final page = _wholeNumber(json['page']);
    final pageSize = _wholeNumber(json['pageSize']);
    final total = _wholeNumber(json['total']);
    final totalPages = _wholeNumber(json['totalPages']);
    final snapshot = _text(json['snapshot']);
    if (page != requestedPage ||
        page < 1 ||
        pageSize != 20 ||
        totalPages != (total + pageSize - 1) ~/ pageSize ||
        (totalPages == 0 ? page != 1 : page > totalPages) ||
        snapshot.isEmpty ||
        (expectedSnapshot != null && snapshot != expectedSnapshot)) {
      _invalid();
    }
    final items = [
      for (final item in _objects(json['items']))
        BotRecord.fromJson(item, userId: userId),
    ];
    if (items.length > pageSize || (total == 0 && items.isNotEmpty)) _invalid();
    return BotRecordsPage._(items, page, totalPages, snapshot);
  }

  /// 当前页记录
  final List<BotRecord> items;

  /// 当前页码
  final int page;

  /// 总页数，空结果为零
  final int totalPages;

  /// 第一页返回的分页范围，翻页时原样传回
  final String snapshot;
}

/// 拒绝不符合托管记录结构的数据
Never _invalid() => throw const FormatException('托管记录格式无效');

/// 读取 JSON 对象
///
/// [value] 接口字段
Map<String, Object?> _object(Object? value) =>
    value is Map<String, Object?> ? value : _invalid();

/// 读取由 JSON 对象组成的数组
///
/// [value] 接口字段
List<Map<String, Object?>> _objects(Object? value) =>
    value is List ? value.map(_object).toList(growable: false) : _invalid();

/// 读取文本字段
///
/// [value] 接口字段
String _text(Object? value) => value is String ? value : _invalid();

/// 读取可省略的普通文本
///
/// [value] 接口字段
String _optionalText(Object? value) => value == null ? '' : _text(value);

/// 读取正整数字符串，首位必须为 1 到 9
///
/// [value] 接口返回的编号或股数
String _id(Object? value) {
  final text = _text(value);
  if (!RegExp(r'^[1-9][0-9]*$').hasMatch(text)) _invalid();
  return text;
}

/// 读取非负安全整数
///
/// [value] 接口字段
int _wholeNumber(Object? value) =>
    value is int && value >= 0 && value <= 9007199254740991
    ? value
    : _invalid();

/// 读取可为空的非负安全整数
///
/// [value] 接口字段
int? _optionalNumber(Object? value) =>
    value == null ? null : _wholeNumber(value);
