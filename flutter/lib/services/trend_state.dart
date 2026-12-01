/**
 * 走势跟随目标（跨页面共享的简单状态）
 */
class TrendTarget {
  static String type = 'red';       // red / blue
  static int num = 8;
  static String tendency = 'balanced'; // hot / cold / balanced
  static bool selected = false;

  static String get display {
    if (!selected) return '未选择';
    final t = tendency == 'hot' ? '走热追热' : tendency == 'cold' ? '冷号回补' : '均衡';
    return '${type == 'red' ? '红' : '蓝'} ${num.toString().padLeft(2, '0')}（$t）';
  }
}
