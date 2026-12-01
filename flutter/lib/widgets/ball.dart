/**
 * 号码球组件
 */
import 'package:flutter/material.dart';

class LotteryBall extends StatelessWidget {
  final String number;
  final bool isBlue;
  final double size;

  const LotteryBall({
    Key? key,
    required this.number,
    this.isBlue = false,
    this.size = 34,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isBlue
              ? [const Color(0xFF42A5F5), const Color(0xFF1565C0)]
              : [const Color(0xFFFF7043), const Color(0xFFC62828)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Text(
        number,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 一排号码球（6红+1蓝）
class BallRow extends StatelessWidget {
  final List<String> red;
  final String blue;
  final double size;

  const BallRow({
    Key? key,
    required this.red,
    required this.blue,
    this.size = 34,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 5,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...red.map((n) => LotteryBall(number: n, size: size)),
        const SizedBox(width: 4),
        const Text('+', style: TextStyle(color: Colors.grey, fontSize: 16)),
        const SizedBox(width: 4),
        LotteryBall(number: blue, isBlue: true, size: size),
      ],
    );
  }
}
