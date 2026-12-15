/// MagrailBot 配置页可管理的任务及其接口键
enum BotTask {
  /// 签到、每周分红和圣殿对战
  rewards('奖励领取'),

  /// ICO 自动参与和自动注资
  ico('ICO'),

  /// 混沌魔方
  chaos('混沌魔方'),

  /// 虚空道标
  guidepost('虚空道标'),

  /// 鲤鱼之眼
  fisheye('鲤鱼之眼'),

  /// 星光碎片
  stardust('星光碎片'),

  /// 自动建塔
  buildTemple('自动建塔');

  /// 创建任务类型
  ///
  /// [label] 配置页显示名称
  const BotTask(this.label);

  /// 配置页显示名称
  final String label;

  /// 公益账户可配置的任务
  bool get allowedForCharity => this == rewards || this == ico;

  /// 新增任务时使用的默认设置
  Map<String, Object?> initialSettings() => switch (this) {
    rewards => {
      'dailyState': false,
      'bonusState': false,
      'scratchState': false,
      'scratchTakeover': true,
      'bonusDay': 6,
    },
    ico => {'mode': 'off', 'amountCents': 500000, 'targets': <Object>[]},
    stardust => {'temples': <String>[]},
    buildTemple => {
      'fridayOnly': false,
      'buildFirst': false,
      'repair': false,
      'targets': <Object>[],
    },
    chaos || guidepost || fisheye => {
      'count': this == chaos ? 3 : (this == guidepost ? 5 : 1),
      'automatic': false,
      'excludeOvercharged': true,
      'requireRefined': true,
      'temples': <String>[],
      'skipMode': 'assets',
      'skipValue': 250,
      'blacklist': <String>[],
      'listMode': 'blacklist',
      'whitelist': <String>[],
      if (this != chaos) 'targets': <Object>[],
      if (this == guidepost) ...{'targetMode': 'targets', 'skipST3': false},
    },
  };
}

/// 保留服务器草稿及完整任务排序的公开托管配置
class BotTaskConfig {
  static const _rewardFields = [
    'dailyState',
    'bonusState',
    'scratchState',
    'scratchTakeover',
    'bonusDay',
  ];

  /// 创建可编辑托管配置
  ///
  /// [_values] 已核对的公开配置字段
  BotTaskConfig._(this._values);

  /// 从服务器配置读取可编辑字段，剔除独立排程时间
  ///
  /// [json] 配置记录中的 config 对象
  factory BotTaskConfig.fromJson(Map<String, Object?> json) {
    final rawOrder = json['taskOrder'];
    final scratchTakeover = json.containsKey('scratchTakeover')
        ? json['scratchTakeover']
        : true;
    if (rawOrder is! List ||
        rawOrder.length != BotTask.values.length ||
        !BotTask.values.every((task) => rawOrder.contains(task.name)) ||
        json['dailyState'] is! bool ||
        json['bonusState'] is! bool ||
        json['scratchState'] is! bool ||
        scratchTakeover is! bool ||
        json['bonusDay'] is! int ||
        json['startTime'] is! String) {
      throw const FormatException('托管配置格式无效');
    }
    final tasks = <String, Object?>{};
    for (final task in BotTask.values.skip(1)) {
      final value = json[task.name];
      if (!json.containsKey(task.name) || (value != null && value is! Map)) {
        throw const FormatException('托管任务格式无效');
      }
      if (value is Map) {
        final values = Map<String, Object?>.from(value);
        if (!task.initialSettings().keys.every(values.containsKey)) {
          throw const FormatException('托管任务缺少设置');
        }
        if (task == BotTask.guidepost &&
            values['targetMode'] == 'collection' &&
            values['targets'] == null) {
          values['targets'] = <Object>[];
        }
        tasks[task.name] = values;
      } else {
        tasks[task.name] = null;
      }
    }
    return BotTaskConfig._({
      ...tasks,
      ...{for (final field in _rewardFields) field: json[field]},
      'scratchTakeover': scratchTakeover,
      'startTime': json['startTime'],
      'taskOrder': List<String>.from(rawOrder),
    });
  }

  final Map<String, Object?> _values;

  /// 全部任务的调度优先顺序
  List<BotTask> get taskOrder => [
    for (final key in _values['taskOrder'] as List<String>)
      BotTask.values.byName(key),
  ];

  /// 北京时间的托管开始整点
  String get startTime => _values['startTime'] as String;

  /// 当前任务已启用的设置或用于添加的初始选项
  ///
  /// [task] 要读取的任务
  Map<String, Object?> settingsFor(BotTask task) {
    if (task == BotTask.rewards) {
      return {for (final field in _rewardFields) field: _values[field]};
    }
    return Map<String, Object?>.from(
      _values[task.name] as Map<String, Object?>? ?? task.initialSettings(),
    );
  }

  /// 当前任务是否出现在配置页
  ///
  /// [task] 要检查的任务
  bool includes(BotTask task) => task == BotTask.rewards
      ? _values['dailyState'] == true ||
            _values['bonusState'] == true ||
            _values['scratchState'] == true
      : _values[task.name] != null;

  /// 使用用户确认的设置添加、修改或移除任务
  ///
  /// [task] 变更的任务
  /// [settings] 完整设置，空值移除任务
  BotTaskConfig withTask(BotTask task, Map<String, Object?>? settings) {
    if (task == BotTask.rewards) {
      return BotTaskConfig._({
        ..._values,
        ...?settings,
        if (settings == null) ...{
          'dailyState': false,
          'bonusState': false,
          'scratchState': false,
        },
      });
    }
    return BotTaskConfig._({..._values, task.name: settings});
  }

  /// 替换共用开始时间
  ///
  /// [startTime] 北京时间整点
  BotTaskConfig withStartTime(String startTime) =>
      BotTaskConfig._({..._values, 'startTime': startTime});

  /// 替换任务顺序，保留未显示任务的相对位置
  ///
  /// [visibleTasks] 用户重新排序后的可见任务
  BotTaskConfig withTaskOrder(List<BotTask> visibleTasks) {
    final moved = visibleTasks.toSet();
    final replacement = visibleTasks.iterator;
    return BotTaskConfig._({
      ..._values,
      'taskOrder': [
        for (final task in taskOrder)
          if (moved.contains(task) && replacement.moveNext())
            replacement.current.name
          else
            task.name,
      ],
    });
  }

  /// 生成用于保存的完整配置，只包含接口允许写入的字段
  ///
  /// [charityOnly] 建立草稿时是否为公益范围
  Map<String, Object?> toJson({required bool charityOnly}) {
    final result = Map<String, Object?>.of(_values);
    for (final task in BotTask.values.skip(1)) {
      if (charityOnly && !task.allowedForCharity) {
        result[task.name] = null;
        continue;
      }
      final values = _values[task.name] as Map<String, Object?>?;
      if (values == null) continue;
      final selected = <String, Object?>{
        for (final key in task.initialSettings().keys) key: values[key],
      };
      final targetFields = switch (task) {
        BotTask.ico => ['icoId', 'characterId', 'level', 'budgetCents'],
        BotTask.guidepost => [
          'characterId',
          'stockLimit',
          'capacityLimit',
          'stopMode',
        ],
        BotTask.buildTemple => ['characterId', 'capacity', 'reserve'],
        _ => null,
      };
      if (task == BotTask.ico && charityOnly) {
        selected['targets'] = <Object>[];
        if (selected['mode'] == 'off') {
          result[task.name] = null;
          continue;
        }
      } else if (targetFields != null) {
        selected['targets'] = [
          for (final target in values['targets'] as List? ?? const [])
            {for (final key in targetFields) key: (target as Map)[key]},
        ];
      }
      result[task.name] = selected;
    }
    if (charityOnly) {
      result['scratchState'] = false;
      result.remove('scratchTakeover');
    }
    return result;
  }
}
