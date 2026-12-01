/**
 * 购彩记录本地存储服务
 */
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lottery.dart';
import 'lottery_service.dart';

class TicketStore {
  static const String _key = 'ssq_tickets_v1';
  final LotteryService lottery;

  TicketStore(this.lottery);

  Future<List<Ticket>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> list = jsonDecode(raw);
      return list.map((e) => Ticket.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<Ticket> tickets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(tickets.map((t) => t.toJson()).toList()),
    );
  }

  Future<void> addTicket(List<String> red, String blue) async {
    final tickets = await load();
    tickets.add(Ticket(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      red: List<String>.from(red),
      blue: blue,
      issue: lottery.nextIssue,
      addedAt: DateTime.now().toIso8601String(),
    ));
    await save(tickets);
  }

  Future<void> removeTicket(String id) async {
    final tickets = await load();
    tickets.removeWhere((t) => t.id == id);
    await save(tickets);
  }

  /// 核对所有未核对的票
  Future<List<Ticket>> checkAll() async {
    final tickets = await load();
    bool changed = false;
    for (final t in tickets) {
      if (t.checked) continue;
      final draw = lottery.records
          .where((r) => r.code == t.issue)
          .toList();
      if (draw.isNotEmpty) {
        t.result = lottery.checkPrize(t.red, t.blue, draw.first);
        t.checked = true;
        t.drawIssue = draw.first.code;
        changed = true;
      }
    }
    if (changed) await save(tickets);
    return tickets;
  }
}
