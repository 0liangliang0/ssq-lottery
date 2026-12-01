/**
 * 双色球数据模型
 */
class DrawRecord {
  final String code;
  final String date;
  final List<String> red;
  final String blue;
  final List<PrizeGrade>? prizegrades;

  DrawRecord({
    required this.code,
    required this.date,
    required this.red,
    required this.blue,
    this.prizegrades,
  });

  factory DrawRecord.fromJson(Map<String, dynamic> json) {
    return DrawRecord(
      code: json['code']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      red: (json['red'] as List).map((e) => e.toString()).toList(),
      blue: json['blue']?.toString() ?? '',
      prizegrades: json['prizegrades'] != null
          ? (json['prizegrades'] as List)
              .map((e) => PrizeGrade.fromJson(e))
              .toList()
          : null,
    );
  }

  int get sum => red.fold(0, (a, b) => a + (int.tryParse(b) ?? 0));
}

class PrizeGrade {
  final int type;
  final String num;
  final String money;

  PrizeGrade({required this.type, required this.num, required this.money});

  factory PrizeGrade.fromJson(Map<String, dynamic> json) {
    return PrizeGrade(
      type: json['type'] is int ? json['type'] : int.tryParse('${json['type']}') ?? 0,
      num: json['num']?.toString() ?? json['typenum']?.toString() ?? '',
      money: json['money']?.toString() ?? json['typemoney']?.toString() ?? '',
    );
  }
}

/// 中奖结果
class PrizeResult {
  final int level;
  final String name;
  final int money;
  final bool isPrize;
  final int hitRed;
  final int hitBlue;
  final String desc;

  PrizeResult({
    required this.level,
    required this.name,
    required this.money,
    required this.isPrize,
    required this.hitRed,
    required this.hitBlue,
    required this.desc,
  });
}

/// 购彩记录
class Ticket {
  final String id;
  final List<String> red;
  final String blue;
  final String issue;
  final String addedAt;
  bool checked;
  PrizeResult? result;
  String? drawIssue;

  Ticket({
    required this.id,
    required this.red,
    required this.blue,
    required this.issue,
    required this.addedAt,
    this.checked = false,
    this.result,
    this.drawIssue,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'red': red,
        'blue': blue,
        'issue': issue,
        'addedAt': addedAt,
        'checked': checked,
        'result': result != null
            ? {
                'level': result!.level,
                'name': result!.name,
                'money': result!.money,
                'isPrize': result!.isPrize,
                'hitRed': result!.hitRed,
                'hitBlue': result!.hitBlue,
                'desc': result!.desc,
              }
            : null,
        'drawIssue': drawIssue,
      };

  factory Ticket.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? r = json['result'];
    return Ticket(
      id: json['id']?.toString() ?? '',
      red: (json['red'] as List).map((e) => e.toString()).toList(),
      blue: json['blue']?.toString() ?? '',
      issue: json['issue']?.toString() ?? '',
      addedAt: json['addedAt']?.toString() ?? '',
      checked: json['checked'] ?? false,
      result: r != null
          ? PrizeResult(
              level: r['level'] ?? 0,
              name: r['name'] ?? '',
              money: r['money'] ?? 0,
              isPrize: r['isPrize'] ?? false,
              hitRed: r['hitRed'] ?? 0,
              hitBlue: r['hitBlue'] ?? 0,
              desc: r['desc'] ?? '',
            )
          : null,
      drawIssue: json['drawIssue'],
    );
  }
}

/// 生成的号码组合
class NumberCombo {
  final List<String> red;
  final String blue;
  final int sum;

  NumberCombo({required this.red, required this.blue, required this.sum});
}
