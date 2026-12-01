/**
 * 双色球选号助手 - 主页面
 */
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/lottery.dart';
import '../services/lottery_service.dart';
import '../services/ticket_store.dart';
import '../services/settings_store.dart';
import '../services/trend_state.dart';
import '../widgets/ball.dart';
import 'predict_screen.dart';
import 'settings_screen.dart';
import 'splash_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppSettings settings;
  final Future<void> Function(AppSettings) onSettingsChanged;
  const HomeScreen({Key? key, required this.settings, required this.onSettingsChanged}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LotteryService _service = LotteryService.empty();
  late TicketStore _ticketStore;
  int _currentIndex = 0;
  bool _loaded = false;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _ticketStore = TicketStore(_service);
    _loadData();
  }

  Future<void> _loadData() async {
    await _service.loadData();
    if (mounted) setState(() => _loaded = true);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      PredictScreen(service: _service, ticketStore: _ticketStore, loaded: _loaded),
      TrendScreen(service: _service, loaded: _loaded),
      HistoryScreen(service: _service),
      TicketsScreen(service: _service, ticketStore: _ticketStore),
      SettingsScreen(
        settings: widget.settings,
        onSettingsChanged: widget.onSettingsChanged,
        totalIssues: _service.records.length,
        latestIssue: _service.nextIssue,
      ),
    ];

    return Stack(
      children: [
    Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.casino, size: 20),
            SizedBox(width: 8),
            Text('双色球选号助手'),
          ],
        ),
        actions: [
          if (_service.latest != null)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '下期: ${_service.nextIssue}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ),
            ),
        ],
      ),
      body: _loaded
          ? IndexedStack(index: _currentIndex, children: pages)
          : const Center(child: CircularProgressIndicator()),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFC62828),
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 11,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.casino), label: '智能选号'),
          BottomNavigationBarItem(icon: Icon(Icons.show_chart), label: '趋势分析'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: '历史数据'),
          BottomNavigationBarItem(icon: Icon(Icons.confirmation_number), label: '我的购彩'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: '设置'),
        ],
      ),
    ),
    // 启动画面（幸运中奖视频）
    if (_showSplash && widget.settings.splashVideo)
      SplashScreen(
        onDone: () => setState(() => _showSplash = false),
      ),
      ],
    );
  }
}

/// ========== 趋势分析页 ==========
class TrendScreen extends StatefulWidget {
  final LotteryService service;
  final bool loaded;
  const TrendScreen({Key? key, required this.service, required this.loaded}) : super(key: key);

  @override
  State<TrendScreen> createState() => _TrendScreenState();
}

class _TrendScreenState extends State<TrendScreen> {
  LotteryService get _service => widget.service;
  int _range = 100;

  // 走势筛选状态
  String _filterType = 'red';
  int _filterNum = 8;
  int _filterPeriods = 50;
  String? _manualTendency;

  @override
  Widget build(BuildContext context) {
    if (!widget.loaded) return const Center(child: CircularProgressIndicator());
    final freq = _service.frequency(_range);
    final omission = _service.omission();
    final recent = _service.records.length > 50
        ? _service.records.sublist(_service.records.length - 50)
        : _service.records;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _buildTrendFilterCard(),
          const SizedBox(height: 4),
          _buildCard(
            title: '号码频率分布',
            trailing: DropdownButton<int>(
              value: _range,
              items: const [
                DropdownMenuItem(value: 50, child: Text('最近50期')),
                DropdownMenuItem(value: 100, child: Text('最近100期')),
                DropdownMenuItem(value: 300, child: Text('最近300期')),
                DropdownMenuItem(value: 500, child: Text('最近500期')),
              ],
              onChanged: (v) => setState(() => _range = v ?? 100),
            ),
            child: SizedBox(
              height: 220,
              child: BarChart(_buildFreqChart(freq)),
            ),
          ),
          _buildCard(
            title: '红球出现频率排行',
            child: _buildRanking(freq['red']!, isCount: true),
          ),
          _buildCard(
            title: '冷号遗漏排行（最久未出）',
            child: _buildRanking(omission['red']!, isCount: false),
          ),
          _buildCard(
            title: '和值走势（最近50期）',
            child: SizedBox(
              height: 200,
              child: LineChart(_buildSumChart(recent)),
            ),
          ),
          _buildCard(title: '开奖概览', child: _buildOverview()),
        ],
      ),
    );
  }

  Widget _buildTrendFilterCard() {
    final maxNum = _filterType == 'red' ? 33 : 16;
    if (_filterNum > maxNum) _filterNum = maxNum;
    final trend = _service.numberTrend(_filterType, _filterNum, _filterPeriods);
    final analysis = _service.analyzeTendency(trend);
    final tendency = _manualTendency ?? analysis['tendency'] as String;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.filter_alt, size: 18, color: Color(0xFFC62828)),
                SizedBox(width: 6),
                Text('号码走势筛选', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 4),
            const Text('查询单号码出现轨迹，可用于走势跟随预测', style: TextStyle(fontSize: 11, color: Colors.grey)),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('球色:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(width: 6),
                DropdownButton<String>(
                  value: _filterType,
                  items: const [
                    DropdownMenuItem(value: 'red', child: Text('红球')),
                    DropdownMenuItem(value: 'blue', child: Text('蓝球')),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _filterType = v ?? 'red';
                      _filterNum = _filterType == 'red' ? 8 : 6;
                      _manualTendency = null;
                    });
                    _syncTrendTarget(tendency: tendency);
                  },
                ),
                const SizedBox(width: 16),
                const Text('号码:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(width: 6),
                DropdownButton<int>(
                  value: _filterNum,
                  items: List.generate(maxNum, (i) => DropdownMenuItem(value: i + 1, child: Text((i + 1).toString().padLeft(2, '0')))),
                  onChanged: (v) {
                    setState(() { _filterNum = v ?? 1; _manualTendency = null; });
                  },
                ),
              ],
            ),
            Row(
              children: [
                const Text('期数:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                const SizedBox(width: 6),
                DropdownButton<int>(
                  value: _filterPeriods,
                  items: const [
                    DropdownMenuItem(value: 30, child: Text('最近30期')),
                    DropdownMenuItem(value: 50, child: Text('最近50期')),
                    DropdownMenuItem(value: 100, child: Text('最近100期')),
                  ],
                  onChanged: (v) {
                    setState(() { _filterPeriods = v ?? 50; _manualTendency = null; });
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _tendencyChip('hot', '近期走热'),
                const SizedBox(width: 6),
                _tendencyChip('cold', '长期遗漏'),
                const SizedBox(width: 6),
                _tendencyChip('balanced', '均衡'),
              ],
            ),
            const SizedBox(height: 10),
            // 时间线
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: trend.asMap().entries.map((e) {
                final hit = e.value;
                return Container(
                  width: 18, height: 18,
                  decoration: BoxDecoration(
                    color: hit ? (_filterType == 'blue' ? Colors.blue : const Color(0xFFC62828)) : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Center(child: Text(hit ? '●' : '·', style: TextStyle(fontSize: 9, color: hit ? Colors.white : Colors.grey))),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8)),
              child: Text(
                '${_filterNum.toString().padLeft(2, '0')} ${_filterType == 'red' ? '红球' : '蓝球'} · 近$_filterPeriods期出现 ${analysis['totalHit']} 次'
                ' · 近10期 ${analysis['recentHit']} 次\n当前遗漏 ${analysis['currentOmission']} 期 · 最大遗漏 ${analysis['maxOmission']} 期 · 判定：${analysis['name']}',
                style: const TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  _syncTrendTarget(tendency: tendency);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已设为走势跟随目标')));
                },
                icon: const Icon(Icons.arrow_forward, size: 16),
                label: const Text('用于走势跟随', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tendencyChip(String key, String label) {
    final active = _manualTendency == key;
    return GestureDetector(
      onTap: () {
        setState(() => _manualTendency = key);
        _syncTrendTarget(tendency: key);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFC62828) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(label, style: TextStyle(fontSize: 12, color: active ? Colors.white : Colors.grey)),
      ),
    );
  }

  void _syncTrendTarget({required String tendency}) {
    TrendTarget.type = _filterType;
    TrendTarget.num = _filterNum;
    TrendTarget.tendency = tendency;
    TrendTarget.selected = true;
  }

  Widget _buildCard({required String title, Widget? trailing, required Widget child}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                if (trailing != null) trailing,
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }

  BarChartData _buildFreqChart(Map<String, List<int>> freq) {
    final bars = List<BarChartRodData>.generate(33, (i) {
      final v = freq['red']![i + 1].toDouble();
      return BarChartRodData(
        toY: v,
        color: v >= 30 ? const Color(0xFFC62828) : const Color(0xFFEF9A9A),
        width: 6,
        borderRadius: BorderRadius.circular(2),
      );
    });
    return BarChartData(
      barGroups: List.generate(33, (i) => BarChartGroupData(x: i, barRods: [bars[i]])),
      titlesData: FlTitlesData(
        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 28)),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: 4,
            getTitlesWidget: (v, meta) => Text(
              (v.toInt() + 1).toString().padLeft(2, '0'),
              style: const TextStyle(fontSize: 9),
            ),
          ),
        ),
        topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
      ),
      borderData: FlBorderData(show: false),
      gridData: FlGridData(show: true, drawVerticalLine: false),
    );
  }

  Widget _buildRanking(List<int> values, {required bool isCount}) {
    final entries = <MapEntry<int, int>>[];
    for (int i = 1; i < values.length; i++) {
      entries.add(MapEntry(i, values[i]));
    }
    entries.sort((a, b) => b.value.compareTo(a.value));
    final top = entries.take(12).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(top.length, (idx) {
        final e = top[idx];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(20)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(radius: 10, backgroundColor: const Color(0xFFC62828), child: Text('${idx + 1}', style: const TextStyle(fontSize: 10, color: Colors.white))),
              const SizedBox(width: 5),
              LotteryBall(number: e.key.toString().padLeft(2, '0'), size: 22),
              const SizedBox(width: 5),
              Text(isCount ? '${e.value}次' : '遗漏${e.value}期', style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
        );
      }),
    );
  }

  LineChartData _buildSumChart(List<DrawRecord> data) {
    final spots = List<FlSpot>.generate(data.length, (i) => FlSpot(i.toDouble(), data[i].sum.toDouble()));
    return LineChartData(
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: const Color(0xFFC62828),
          barWidth: 2,
          dotData: FlDotData(show: false),
          belowBarData: BarAreaData(show: true, color: const Color(0xFFC62828).withOpacity(0.1)),
        ),
      ],
      titlesData: FlTitlesData(show: false),
      borderData: FlBorderData(show: false),
      gridData: FlGridData(show: true, drawVerticalLine: false),
    );
  }

  Widget _buildOverview() {
    final stats = [
      {'label': '总开奖期数', 'value': _service.records.length.toString()},
      {'label': '最新一期', 'value': _service.latest?.code ?? '-'},
      {'label': '数据起始', 'value': _service.records.isNotEmpty ? _service.records.first.date.substring(0, 4) : '-'},
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 2.5,
      children: stats.map((s) => Card(
        color: Colors.grey.shade50,
        child: Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s['value']!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFFC62828))),
            Text(s['label']!, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        )),
      )).toList(),
    );
  }
}

/// ========== 历史数据页 ==========
class HistoryScreen extends StatefulWidget {
  final LotteryService service;
  const HistoryScreen({Key? key, required this.service}) : super(key: key);

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final reversed = widget.service.records.reversed.toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: '输入期号搜索，如 2026138',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true,
              fillColor: Colors.white,
            ),
            onSubmitted: (_) => _search(),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: reversed.length,
            itemBuilder: (context, index) {
              final r = reversed[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: SizedBox(
                    width: 70,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.code, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        Text(r.date, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                      ],
                    ),
                  ),
                  title: BallRow(red: r.red, blue: r.blue, size: 24),
                  subtitle: Text('和值: ${r.sum}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _search() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return;
    final idx = widget.service.records.indexWhere((r) => r.code == q || r.code.endsWith(q));
    if (idx >= 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('找到第 ${widget.service.records[idx].code} 期')));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('未找到该期号')));
    }
  }
}

/// ========== 我的购彩页 ==========
class TicketsScreen extends StatefulWidget {
  final LotteryService service;
  final TicketStore ticketStore;
  const TicketsScreen({Key? key, required this.service, required this.ticketStore}) : super(key: key);

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  List<Ticket> _tickets = [];
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final tickets = await widget.ticketStore.checkAll();
    if (mounted) setState(() { _tickets = tickets; _ready = true; });
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    if (_tickets.isEmpty) {
      return const Center(child: Text('还没有购彩记录，去"智能选号"生成号码并加入吧', style: TextStyle(color: Colors.grey)));
    }
    final wonCount = _tickets.where((t) => t.result?.isPrize == true).length;
    final totalMoney = _tickets.fold<int>(0, (s, t) => s + (t.result?.money ?? 0));
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
          child: Text(
            '共 ${_tickets.length} 注' + (wonCount > 0 ? '  ·  中奖 $wonCount 注  ·  ¥$totalMoney' : ''),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: _tickets.length,
            itemBuilder: (context, index) {
              final t = _tickets[_tickets.length - 1 - index];
              final won = t.result?.isPrize == true;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                color: won ? const Color(0xFFFFFDF5) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: won ? const BorderSide(color: Color(0xFFF9A825)) : BorderSide.none,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('购彩期号: ${t.issue}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                          InkWell(
                            onTap: () async {
                              await widget.ticketStore.removeTicket(t.id);
                              _refresh();
                            },
                            child: const Text('删除', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      BallRow(red: t.red, blue: t.blue, size: 26),
                      const SizedBox(height: 8),
                      _buildResult(t),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildResult(Ticket t) {
    if (!t.checked || t.result == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(6)),
        child: const Text('等待开奖核对...', style: TextStyle(color: Colors.blue, fontSize: 12)),
      );
    }
    final r = t.result!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: r.isPrize ? Colors.orange.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        r.isPrize
            ? '🎉 ${r.name} · ${r.money > 0 ? "奖金 ¥${r.money}" : "奖金待公布"} · ${r.desc}'
            : '未中奖 · ${r.desc}',
        style: TextStyle(
          color: r.isPrize ? Colors.orange.shade800 : Colors.grey,
          fontSize: 12,
          fontWeight: r.isPrize ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}
