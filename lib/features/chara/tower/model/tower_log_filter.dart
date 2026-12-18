/// 通天塔日志可选的筛选类型
enum TowerLogFilter {
  /// 显示所有日志
  all(null, '全部'),

  /// 增加星之力
  starForce(0, '星之力'),

  /// 受到攻击
  attacked(1, '受到攻击'),

  /// 使用鲤鱼之眼
  fishEye(2, '鲤鱼之眼'),

  /// 精炼成功
  refineSuccess(3, '精炼成功'),

  /// 精炼失败
  refineFailure(4, '精炼失败'),

  /// 提升星级
  starUpgrade(5, '星级提升');

  /// 创建日志筛选选项
  ///
  /// [type] Bot 接口的日志类型，全部时为空
  /// [label] 顶部筛选按钮文案
  const TowerLogFilter(this.type, this.label);

  /// Bot 接口的日志类型，全部时为空
  final int? type;

  /// 顶部筛选按钮文案
  final String label;
}
