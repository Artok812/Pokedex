import 'package:flutter/material.dart';

class StatBar extends StatefulWidget {
  final String label;
  final int value;
  final int maxValue;
  final Color color;
  final Duration animationDuration;

  const StatBar({
    super.key,
    required this.label,
    required this.value,
    this.maxValue = 255,
    required this.color,
    this.animationDuration = const Duration(milliseconds: 800),
  });

  @override
  State<StatBar> createState() => _StatBarState();
}

class _StatBarState extends State<StatBar> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.animationDuration,
    );
    _animation = Tween<double>(
      begin: 0,
      end: widget.value / widget.maxValue,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(StatBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _animation = Tween<double>(
        begin: 0,
        end: widget.value / widget.maxValue,
      ).animate(CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ));
      _controller
        ..reset()
        ..forward();
    }
  }

  static const Map<String, String> _statAbbreviations = {
    'hp': 'HP',
    'attack': 'Attack',
    'defense': 'Defence',
    'special-attack': 'Spl. Att',
    'special-defense': 'Spl. Def',
    'speed': 'Speed',
  };

  @override
  Widget build(BuildContext context) {
    final abbreviation = _statAbbreviations[widget.label] ?? widget.label;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 75,
            child: Text(
              abbreviation,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 36,
            child: Text(
              widget.value.toString(),
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Container(
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: Colors.grey[800],
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _animation.value,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        gradient: LinearGradient(
                          colors: [
                            widget.color.withValues(alpha: 0.7),
                            widget.color,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: widget.color.withValues(alpha: 0.4),
                            blurRadius: 6,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Helper to get color based on stat value
Color getStatColor(int value) {
  if (value < 30) return const Color(0xFFFF5252); // Red (Bad: 1-29)
  if (value < 60) return const Color(0xFFFF9100); // Orange (Poor: 30-59)
  if (value < 90) return const Color(0xFFFFD600); // Yellow (Fair: 60-89)
  if (value < 120) return const Color(0xFFAEEA00); // Light Green (Good: 90-119)
  if (value < 150) return const Color(0xFF00E676); // Green (Great: 120-149)
  return const Color(0xFF00E5FF); // Cyan/Light Blue (Excellent: 150+)
}
