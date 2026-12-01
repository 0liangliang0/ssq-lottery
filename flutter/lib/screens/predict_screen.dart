/**
 * 智能选号页
 */
import 'package:flutter/material.dart';
import '../models/lottery.dart';
import '../services/lottery_service.dart';
import '../services/ticket_store.dart';
import '../services/trend_state.dart';
import '../widgets/ball.dart';

class PredictScreen extends StatefulWidget {
  final LotteryService service;
  final TicketStore ticketStore;
  final bool loaded;
  const PredictScreen({Key? key, required this.service, required this.ticketStore, required this.loaded})
      : super(key: key);

  @override
  State<PredictScreen> createState() => _PredictScreenState();
}

class _PredictScreenState extends State<PredictScreen> {
  String _mode = 'random';
  int _count = 5;
  List<NumberCombo> _generated = [];

  // 自定义条件
  final _redMinCtrl = TextEditingController(text: '1');
  final _redMaxCtrl = TextEditingController(text: '33');
  final _blueMinCtrl = TextEditingController(text: '1');
  final _blueMaxCtrl = TextEditingController(text: '16');
  final _mustRedCtrl = TextEditingController();
  final _mustBlueCtrl = TextEditingController();
  final _excludeRedCtrl = TextEditingController();
  final _excludeBlueCtrl = TextEditingController();
  final _sumMinCtrl = TextEditingController(text: '60');
  final _sumMaxCtrl = TextEditingController(text: '140');

  static const modes = [
    {'key': 'random', 'name': '纯随机', 'icon': Icons.casino, 'desc': '完全随机'},
    {'key': 'hot', 'name': '热号优先', 'icon': Icons.local_fire_department, 'desc': '历史高频'},
    {'key': 'trend', 'name': '趋势分析', 'icon': Icons.trending_up, 'desc': '热号+冷号'},
    {'key': 'probability', 'name': '概率加权', 'icon': Icons.balance, 'desc': '全历史概率'},
    {'key': 'custom', 'name': '自定义', 'icon': Icons.edit, 'desc': '自主输入'},
    {'key': 'follow', 'name': '走势跟随', 'icon': Icons.my_location, 'desc': '按筛选走势'},
  ];

  @override
  Widget build(BuildContext context) {
    if (!widget.loaded) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          // 最新开奖横幅
          if (widget.service.latest != null)
            Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text('最新开奖 第 ${widget.service.latest!.code} 期',
                        style: const TextStyle(fontSize: 13, color: Colors.grey)),
                    const SizedBox(height: 10),
                    BallRow(red: widget.service.latest!.red, blue: widget.service.latest!.blue),
                    const SizedBox(height: 8),
                    Text('开奖日期: ${widget.service.latest!.date}',
                        style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          // 模式选择
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('生成号码', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('选择生成策略，或自定义条件', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 16),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 1.1,
                    children: modes.map((m) {
                      final active = _mode == m['key'];
                      return GestureDetector(
                        onTap: () => setState(() => _mode = m['key'] as String),
                        child: Container(
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: active ? const Color(0xFFFFEBEE) : Colors.white,
                            border: Border.all(color: active ? const Color(0xFFC62828) : Colors.grey.shade300, width: 2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(m['icon'] as IconData, size: 24, color: active ? const Color(0xFFC62828) : Colors.grey),
                              const SizedBox(height: 4),
                              Text(m['name'] as String, style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.bold : FontWeight.normal)),
                              Text(m['desc'] as String, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  if (_mode == 'custom')
                    _buildCustomPanel()
                  else if (_mode == 'follow')
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(10)),
                      child: Text('当前跟随：${TrendTarget.display}（在趋势分析页设置）',
                          style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    )
                  else
                    _buildCountSelector(),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _generate,
                      icon: const Icon(Icons.casino),
                      label: const Text('生成号码'),
                      style: ElevatedButton.styleFrom(
                        primary: const Color(0xFFC62828),
                        onPrimary: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 生成结果
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('生成结果', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      if (_generated.isNotEmpty)
                        TextButton(onPressed: _addAll, child: const Text('全部加入购彩单 →')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_generated.isEmpty)
                    const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('点击上方"生成号码"开始选号', style: TextStyle(color: Colors.grey))))
                  else
                    Column(
                      children: _generated.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final n = entry.value;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(10)),
                          child: Row(
                            children: [
                              Expanded(child: BallRow(red: n.red, blue: n.blue, size: 26)),
                              TextButton(
                                onPressed: () => _addOne(idx),
                                child: const Text('+ 加入', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('⚠️ 彩票有风险，投注需谨慎。预测结果仅供参考，不保证中奖。',
              style: TextStyle(fontSize: 11, color: Colors.grey), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildCountSelector() {
    return Row(
      children: [
        const Text('生成注数:', style: TextStyle(fontSize: 13, color: Colors.grey)),
        const SizedBox(width: 12),
        ...[1, 5, 10, 20].map((c) => Container(
          margin: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text('$c'),
            selected: _count == c,
            onSelected: (_) => setState(() => _count = c),
            selectedColor: const Color(0xFFC62828),
            labelStyle: TextStyle(color: _count == c ? Colors.white : Colors.black, fontSize: 12),
            backgroundColor: Colors.grey.shade100,
          ),
        )).toList(),
      ],
    );
  }

  Widget _buildCustomPanel() {
    return Column(
      children: [
        _inputRow('红球范围', _redMinCtrl, _redMaxCtrl),
        _inputRow('蓝球范围', _blueMinCtrl, _blueMaxCtrl),
        _inputRow('和值范围', _sumMinCtrl, _sumMaxCtrl),
        _singleInput('必选红球 (逗号分隔)', _mustRedCtrl),
        _singleInput('必选蓝球 (逗号分隔)', _mustBlueCtrl),
        _singleInput('排除红球 (逗号分隔)', _excludeRedCtrl),
        _singleInput('排除蓝球 (逗号分隔)', _excludeBlueCtrl),
      ],
    );
  }

  Widget _inputRow(String label, TextEditingController a, TextEditingController b) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey))),
          SizedBox(width: 60, child: TextField(controller: a, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          const Text('-'),
          const SizedBox(width: 8),
          SizedBox(width: 60, child: TextField(controller: b, keyboardType: TextInputType.number, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
        ],
      ),
    );
  }

  Widget _singleInput(String label, TextEditingController ctrl) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey))),
          Expanded(child: TextField(controller: ctrl, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '如: 01,05,12'))),
        ],
      ),
    );
  }

  List<int> _parseList(String s) {
    return s.split(RegExp(r'[,，\s]+')).map((e) => int.tryParse(e.trim()) ?? 0).where((n) => n > 0).toList();
  }

  void _generate() {
    List<NumberCombo> result;
    if (_mode == 'custom') {
      result = widget.service.generate(
        mode: 'custom',
        count: 5,
        mustRed: _parseList(_mustRedCtrl.text),
        mustBlue: _parseList(_mustBlueCtrl.text),
        excludeRed: _parseList(_excludeRedCtrl.text),
        excludeBlue: _parseList(_excludeBlueCtrl.text),
        redMin: int.tryParse(_redMinCtrl.text) ?? 1,
        redMax: int.tryParse(_redMaxCtrl.text) ?? 33,
        blueMin: int.tryParse(_blueMinCtrl.text) ?? 1,
        blueMax: int.tryParse(_blueMaxCtrl.text) ?? 16,
        sumMin: int.tryParse(_sumMinCtrl.text) ?? 0,
        sumMax: int.tryParse(_sumMaxCtrl.text) ?? 200,
      );
    } else if (_mode == 'follow') {
      if (!TrendTarget.selected) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请先在趋势分析页选择走势号码')));
        return;
      }
      result = widget.service.generate(
        mode: 'follow',
        count: _count,
        follow: {
          'type': TrendTarget.type,
          'num': TrendTarget.num,
          'tendency': TrendTarget.tendency,
        },
      );
    } else {
      result = widget.service.generate(mode: _mode, count: _count);
    }
    setState(() => _generated = result);
    if (result.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('条件太严格，请放宽条件')));
    }
  }

  Future<void> _addOne(int idx) async {
    final n = _generated[idx];
    await widget.ticketStore.addTicket(n.red, n.blue);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已加入购彩单')));
  }

  Future<void> _addAll() async {
    for (final n in _generated) {
      await widget.ticketStore.addTicket(n.red, n.blue);
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('已加入 ${_generated.length} 注')));
  }
}
