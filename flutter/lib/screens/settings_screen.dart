/**
 * 设置页 - 主题切换、启动视频开关、数据信息
 */
import 'package:flutter/material.dart';
import '../services/settings_store.dart';

class SettingsScreen extends StatelessWidget {
  final AppSettings settings;
  final Future<void> Function(AppSettings) onSettingsChanged;
  final int totalIssues;
  final String latestIssue;

  const SettingsScreen({
    Key? key,
    required this.settings,
    required this.onSettingsChanged,
    required this.totalIssues,
    required this.latestIssue,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _sectionTitle('外观'),
        _card([
          ListTile(
            leading: const Icon(Icons.palette, color: Color(0xFFC62828)),
            title: const Text('界面主题', style: TextStyle(fontSize: 14)),
            subtitle: const Text('选择浅色、深色或跟随系统', style: TextStyle(fontSize: 11)),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
            child: Row(
              children: [
                _themeButton(context, 'light', '浅色'),
                const SizedBox(width: 8),
                _themeButton(context, 'dark', '深色'),
                const SizedBox(width: 8),
                _themeButton(context, 'system', '跟随系统'),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 8),
        _sectionTitle('启动画面'),
        _card([
          SwitchListTile(
            secondary: const Icon(Icons.movie, color: Color(0xFFC62828)),
            title: const Text('幸运中奖动画', style: TextStyle(fontSize: 14)),
            subtitle: const Text('启动时播放中奖庆祝视频', style: TextStyle(fontSize: 11)),
            value: settings.splashVideo,
            onChanged: (v) => onSettingsChanged(settings.copyWith(splashVideo: v)),
          ),
        ]),
        const SizedBox(height: 8),
        _sectionTitle('数据'),
        _card([
          ListTile(
            leading: const Icon(Icons.data_usage, color: Color(0xFFC62828)),
            title: const Text('开奖数据', style: TextStyle(fontSize: 14)),
            subtitle: Text('共 $totalIssues 期 · 下期 $latestIssue', style: const TextStyle(fontSize: 11)),
          ),
        ]),
        const SizedBox(height: 20),
        Center(
          child: Column(
            children: [
              Text('双色球选号助手 v1.1', style: TextStyle(fontSize: 12, color: Colors.grey)),
              SizedBox(height: 4),
              Text('数据来源：中国福彩网 & 中彩网', style: TextStyle(fontSize: 11, color: Colors.grey)),
              SizedBox(height: 12),
              Text('彩票有风险，投注需谨慎', style: TextStyle(fontSize: 12, color: Color(0xFFC62828))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String t) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
      child: Text(t, style: const TextStyle(fontSize: 13, color: Colors.grey, fontWeight: FontWeight.w600)),
    );
  }

  Widget _card(List<Widget> children) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(children: children),
    );
  }

  Widget _themeButton(BuildContext context, String value, String label) {
    final active = settings.theme == value;
    return Expanded(
      child: ElevatedButton(
        onPressed: () => onSettingsChanged(settings.copyWith(theme: value)),
        style: ElevatedButton.styleFrom(
          primary: active ? const Color(0xFFC62828) : (Theme.of(context).brightness == Brightness.dark ? Colors.grey.shade800 : Colors.grey.shade200),
          onPrimary: active ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.black87),
          padding: const EdgeInsets.symmetric(vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
