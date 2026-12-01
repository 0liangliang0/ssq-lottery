/**
 * 双色球核心服务：数据加载、中奖判定、统计、号码生成
 */
import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';
import '../models/lottery.dart';

class LotteryService {
  List<DrawRecord> _records = [];
  List<DrawRecord> get records => _records;

  /// 加载内置历史数据
  Future<void> loadData() async {
    final String raw = await rootBundle.loadString('assets/data/ssq_history.json');
    final Map<String, dynamic> json = jsonDecode(raw);
    final List<dynamic> data = json['data'] ?? [];
    _records = data.map((e) => DrawRecord.fromJson(e)).toList();
    _records.sort((a, b) => a.code.compareTo(b.code));
  }

  DrawRecord? get latest => _records.isEmpty ? null : _records.last;

  String get nextIssue {
    if (_records.isEmpty) return '';
    final last = _records.last.code;
    final year = last.substring(0, 4);
    final no = int.parse(last.substring(4)) + 1;
    return '$year${no.toString().padLeft(3, '0')}';
  }

  /// 中奖判定
  PrizeResult checkPrize(
    List<String> userRed,
    String userBlue,
    DrawRecord draw,
  ) {
    final redSet = draw.red.map((e) => int.tryParse(e) ?? 0).toSet();
    final hitRed = userRed.where((n) => redSet.contains(int.tryParse(n) ?? 0)).length;
    final hitBlue = (int.tryParse(userBlue) ?? 0) == (int.tryParse(draw.blue) ?? 0) ? 1 : 0;

    int level = 0;
    String name = '未中奖';
    int money = 0;

    if (hitRed == 6 && hitBlue == 1) {
      level = 1; name = '一等奖';
    } else if (hitRed == 6 && hitBlue == 0) {
      level = 2; name = '二等奖';
    } else if (hitRed == 5 && hitBlue == 1) {
      level = 3; name = '三等奖'; money = 3000;
    } else if ((hitRed == 5 && hitBlue == 0) || (hitRed == 4 && hitBlue == 1)) {
      level = 4; name = '四等奖'; money = 200;
    } else if ((hitRed == 4 && hitBlue == 0) || (hitRed == 3 && hitBlue == 1)) {
      level = 5; name = '五等奖'; money = 10;
    } else if (hitBlue == 1 && hitRed <= 2) {
      level = 6; name = '六等奖'; money = 5;
    }

    // 浮动奖金
    if ((level == 1 || level == 2) && draw.prizegrades != null) {
      try {
        final pg = draw.prizegrades!.firstWhere((p) => p.type == level);
        final val = pg.money.replaceAll(',', '');
        final parsed = int.tryParse(val);
        if (parsed != null) money = parsed;
      } catch (_) {}
    }

    return PrizeResult(
      level: level,
      name: name,
      money: money,
      isPrize: level > 0,
      hitRed: hitRed,
      hitBlue: hitBlue,
      desc: level > 0 ? '中$hitRed红${hitBlue > 0 ? "+蓝" : ""}' : '中$hitRed红${hitBlue > 0 ? "+蓝" : ""}，未达奖级',
    );
  }

  /// 频率统计
  Map<String, List<int>> frequency([int limit = 0]) {
    final data = limit > 0 ? _records.sublist(max(0, _records.length - limit)) : _records;
    final red = List<int>.filled(34, 0);
    final blue = List<int>.filled(17, 0);
    for (final r in data) {
      for (final n in r.red) {
        final v = int.tryParse(n) ?? 0;
        if (v >= 1 && v <= 33) red[v]++;
      }
      final b = int.tryParse(r.blue) ?? 0;
      if (b >= 1 && b <= 16) blue[b]++;
    }
    return {'red': red, 'blue': blue};
  }

  /// 遗漏统计
  Map<String, List<int>> omission() {
    final red = List<int>.filled(34, 0);
    final blue = List<int>.filled(17, 0);
    final redSeen = List<bool>.filled(34, false);
    final blueSeen = List<bool>.filled(17, false);
    for (int i = _records.length - 1; i >= 0; i--) {
      final r = _records[i];
      for (final n in r.red) {
        final v = int.tryParse(n) ?? 0;
        if (v >= 1 && v <= 33 && !redSeen[v]) {
          redSeen[v] = true;
          red[v] = _records.length - 1 - i;
        }
      }
      final b = int.tryParse(r.blue) ?? 0;
      if (b >= 1 && b <= 16 && !blueSeen[b]) {
        blueSeen[b] = true;
        blue[b] = _records.length - 1 - i;
      }
    }
    return {'red': red, 'blue': blue};
  }

  /// 单号码走势轨迹：返回最近 periods 期是否命中
  List<bool> numberTrend(String type, int num, int periods) {
    final data = _records.sublist(max(0, _records.length - periods));
    return data.map((r) {
      if (type == 'blue') return int.tryParse(r.blue) == num;
      return r.red.any((n) => int.tryParse(n) == num);
    }).toList();
  }

  /// 分析走势倾向
  Map<String, dynamic> analyzeTendency(List<bool> trend) {
    final recent = trend.sublist(max(0, trend.length - 10));
    final recentHit = recent.where((v) => v).length;
    final totalHit = trend.where((v) => v).length;
    int currentOmission = 0;
    for (int i = trend.length - 1; i >= 0; i--) {
      if (trend[i]) break;
      currentOmission++;
    }
    int maxOmission = 0, streak = 0;
    for (final v in trend) {
      if (v) { maxOmission = max(maxOmission, streak); streak = 0; }
      else streak++;
    }
    maxOmission = max(maxOmission, streak);
    String tendency = 'balanced';
    if (recentHit >= 4) tendency = 'hot';
    else if (currentOmission >= max(8, (maxOmission * 0.7).round())) tendency = 'cold';
    final name = tendency == 'hot' ? '近期走热' : tendency == 'cold' ? '长期遗漏' : '走势均衡';
    return {
      'tendency': tendency,
      'name': name,
      'recentHit': recentHit,
      'totalHit': totalHit,
      'currentOmission': currentOmission,
      'maxOmission': maxOmission,
    };
  }

  /// 加权随机
  List<int> _weightedPick(List<int> pool, List<int> weights, int count) {
    final p = List<int>.from(pool);
    final w = List<int>.from(weights);
    final chosen = <int>[];
    final rng = Random();
    for (int k = 0; k < count && p.isNotEmpty; k++) {
      final total = w.fold<int>(0, (a, b) => a + b);
      double r = rng.nextDouble() * total;
      int idx = 0;
      for (; idx < p.length; idx++) {
        r -= w[idx];
        if (r <= 0) break;
      }
      if (idx >= p.length) idx = p.length - 1;
      chosen.add(p[idx]);
      p.removeAt(idx);
      w.removeAt(idx);
    }
    return chosen;
  }

  List<int> _shuffle(List<int> input) {
    final a = List<int>.from(input);
    final rng = Random();
    for (int i = a.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final t = a[i]; a[i] = a[j]; a[j] = t;
    }
    return a;
  }

  /// 生成号码
  List<NumberCombo> generate({
    required String mode,
    required int count,
    List<int> mustRed = const [],
    List<int> mustBlue = const [],
    List<int> excludeRed = const [],
    List<int> excludeBlue = const [],
    int redMin = 1,
    int redMax = 33,
    int blueMin = 1,
    int blueMax = 16,
    int sumMin = 0,
    int sumMax = 200,
    Map<String, dynamic>? follow, // {type:'red'|'blue', num:int, tendency:'hot'|'cold'|'balanced'}
  }) {
    if (_records.isEmpty) return [];
    final recent = _records.sublist(max(0, _records.length - 100));
    final freqAll = frequency(0);
    final recentService = LotteryService._fromRecords(recent);
    final freqRecent = recentService.frequency(0);
    final omissionData = omission();

    redMin = redMin.clamp(1, 33);
    redMax = redMax.clamp(1, 33);
    blueMin = blueMin.clamp(1, 16);
    blueMax = blueMax.clamp(1, 16);

    final exclRedSet = excludeRed.toSet();
    final exclBlueSet = excludeBlue.toSet();
    List<int> redPool = List.generate(redMax - redMin + 1, (i) => redMin + i)
        .where((n) => !exclRedSet.contains(n)).toList();
    List<int> bluePool = List.generate(blueMax - blueMin + 1, (i) => blueMin + i)
        .where((n) => !exclBlueSet.contains(n)).toList();
    for (final n in mustRed) if (!redPool.contains(n)) redPool.add(n);
    for (final n in mustBlue) if (!bluePool.contains(n)) bluePool.add(n);
    if (redPool.length < 6 || bluePool.isEmpty) return [];

    final results = <NumberCombo>[];
    int attempts = 0;
    final maxAttempts = count * 500;

    while (results.length < count && attempts < maxAttempts) {
      attempts++;
      List<int> redSelected;
      int blueSelected;

      if (mode == 'random') {
        redSelected = _shuffle(redPool).sublist(0, 6);
        blueSelected = _shuffle(bluePool)[0];
      } else if (mode == 'hot') {
        final rw = redPool.map((n) => freqAll['red']![n] + 1).toList();
        redSelected = _weightedPick(redPool, rw, 6);
        final bw = bluePool.map((n) => freqAll['blue']![n] + 1).toList();
        blueSelected = _weightedPick(bluePool, bw, 1)[0];
      } else if (mode == 'trend') {
        final rw = redPool.map((n) => freqRecent['red']![n] * 2 + omissionData['red']![n] ~/ 2 + 1).toList();
        redSelected = _weightedPick(redPool, rw, 6);
        final bw = bluePool.map((n) => freqRecent['blue']![n] * 2 + omissionData['blue']![n] ~/ 2 + 1).toList();
        blueSelected = _weightedPick(bluePool, bw, 1)[0];
      } else if (mode == 'probability') {
        final rw = redPool.map((n) => pow(freqAll['red']![n] + 1, 1.5).toInt() + 1).toList();
        redSelected = _weightedPick(redPool, rw, 6);
        final bw = bluePool.map((n) => pow(freqAll['blue']![n] + 1, 1.5).toInt() + 1).toList();
        blueSelected = _weightedPick(bluePool, bw, 1)[0];
      } else if (mode == 'follow' && follow != null && follow['num'] != null) {
        final target = follow['num'] as int;
        final tendency = follow['tendency'] as String? ?? 'balanced';
        final followWeight = tendency == 'hot' ? 9000 : tendency == 'cold' ? 5000 : 2000;
        final isRed = follow['type'] != 'blue';
        if (isRed) {
          final rw = redPool.map((n) => n == target ? followWeight : freqAll['red']![n] + 1).toList();
          redSelected = _weightedPick(redPool, rw, 6);
          final bw = bluePool.map((n) => freqRecent['blue']![n] * 2 + 1).toList();
          blueSelected = _weightedPick(bluePool, bw, 1)[0];
        } else {
          final rw = redPool.map((n) => freqRecent['red']![n] * 2 + omissionData['red']![n] ~/ 2 + 1).toList();
          redSelected = _weightedPick(redPool, rw, 6);
          final bw = bluePool.map((n) => n == target ? followWeight : freqAll['blue']![n] + 1).toList();
          blueSelected = _weightedPick(bluePool, bw, 1)[0];
        }
      } else {
        final rw = redPool.map((n) => mustRed.contains(n) ? 10000 : freqAll['red']![n] + 1).toList();
        redSelected = _weightedPick(redPool, rw, 6);
        final bw = bluePool.map((n) => mustBlue.contains(n) ? 10000 : freqAll['blue']![n] + 1).toList();
        blueSelected = _weightedPick(bluePool, bw, 1)[0];
      }

      // 走势跟随：目标号强制纳入
      if (mode == 'follow' && follow != null && follow['num'] != null) {
        final target = follow['num'] as int;
        if (follow['type'] != 'blue') {
          if (!redSelected.contains(target)) {
            if (redSelected.length >= 6) redSelected[5] = target;
            else redSelected.add(target);
          }
        } else {
          blueSelected = target;
        }
      }

      // 必选号强制纳入
      for (final n in mustRed) {
        if (!redSelected.contains(n)) {
          if (redSelected.length >= 6) redSelected[5] = n;
          else redSelected.add(n);
        }
      }
      redSelected = redSelected.toSet().toList();
      if (redSelected.length != 6) continue;
      if (mustBlue.isNotEmpty && !mustBlue.contains(blueSelected)) blueSelected = mustBlue.first;

      final sum = redSelected.fold<int>(0, (a, b) => a + b);
      if (sum < sumMin || sum > sumMax) continue;
      redSelected.sort();
      results.add(NumberCombo(
        red: redSelected.map((n) => n.toString().padLeft(2, '0')).toList(),
        blue: blueSelected.toString().padLeft(2, '0'),
        sum: sum,
      ));
    }
    return results;
  }

  /// 内部构造方法（用于统计子集）
  LotteryService._fromRecords(List<DrawRecord> records) {
    _records = records;
  }

  factory LotteryService.empty() => LotteryService._fromRecords([]);
}
