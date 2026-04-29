import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:drum_trainer/core/sfx_manager.dart';

/// A self-contained panel that shows the Personal Best picker + history graph.
///
/// Exposes `onSavePersonalBest` which should persist the value and return
/// the updated history list for the rudiment.
class RudimentPersonalBestPanel extends StatefulWidget {
  final int? rudimentIndex;
  final int initialPersonalBest;
  final List<int> initialHistory;
  final Future<List<int>> Function(int newPersonalBest) onSavePersonalBest;
  const RudimentPersonalBestPanel({
    super.key,
    this.rudimentIndex,
    required this.initialPersonalBest,
    required this.initialHistory,
    required this.onSavePersonalBest,
  });

  @override
  State<RudimentPersonalBestPanel> createState() => _RudimentPersonalBestPanelState();
}

class _RudimentPersonalBestPanelState extends State<RudimentPersonalBestPanel> {
  late int _selectedBpm;
  late List<int> _history;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedBpm = widget.initialPersonalBest;
    _history = List<int>.from(widget.initialHistory);
  }

  Future<void> _handleSave() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final newHistory = await widget.onSavePersonalBest(_selectedBpm);
      if (!mounted) return;
      setState(() {
        _history = newHistory;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Picker + Save
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Personal Best BPM:',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),

              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 120,
                      child: CupertinoPicker(
                        scrollController: FixedExtentScrollController(
                          initialItem: (_selectedBpm - 40).clamp(0, 260),
                        ),
                        itemExtent: 36,
                        backgroundColor: const Color(0xFF1A1A1C),
                        onSelectedItemChanged: (int index) {
                          setState(() => _selectedBpm = 40 + index);
                        },
                        children: List.generate(
                          261,
                          (index) => Center(
                            child: Text(
                              '${40 + index} BPM',
                              style: const TextStyle(
                                fontSize: 20,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _saving
                        ? null
                        : () async {
                            try {
                              SfxManager.instance.playAsset('assets/sfx/save.mp3');
                            } catch (_) {}
                            await _handleSave();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    ),
                    child: const Text('Save'),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Current: $_selectedBpm BPM',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Graph header + chart inside same box
        Container(
          margin: const EdgeInsets.only(top: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1C),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Previous 6 Personal Bests",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                "Track your progress over time",
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              if (_history.isNotEmpty)
                RepaintBoundary(
                  child: SizedBox(
                    height: 120,
                    child: BpmHistoryGraphDark(bpmHistory: _history),
                  ),
                )
              else
                Container(
                  height: 120,
                  alignment: Alignment.center,
                  child: const Text('No history yet', style: TextStyle(color: Colors.white60)),
                ),
            ],
          ),
        ),

        const SizedBox(height: 12),


      ],
    );
  }
}

class BpmHistoryGraphDark extends StatelessWidget {
  final List<int> bpmHistory;
  const BpmHistoryGraphDark({super.key, required this.bpmHistory});

  @override
  Widget build(BuildContext context) {
    final trimmedHistory = bpmHistory.length > 6
        ? bpmHistory.sublist(bpmHistory.length - 6)
        : bpmHistory;

    final points = List.generate(
      trimmedHistory.length,
      (i) => FlSpot(i.toDouble(), trimmedHistory[i].toDouble()),
    );

    const chartHeight = 120.0;
    const verticalPadding = 8.0;

    const minX = 0.0;
    const maxX = 5.0;
    final minY = trimmedHistory.isNotEmpty
        ? trimmedHistory.reduce((a, b) => a < b ? a : b).toDouble() - 5
        : 0.0;
    final maxY = trimmedHistory.isNotEmpty
        ? trimmedHistory.reduce((a, b) => a > b ? a : b).toDouble() + 5
        : 10.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final chartWidth = constraints.maxWidth;
        return SizedBox(
          height: chartHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: verticalPadding),
                child: LineChart(
                  LineChartData(
                    minX: minX,
                    maxX: maxX,
                    minY: minY,
                    maxY: maxY,
                    titlesData: const FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    ),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: points,
                        isCurved: true,
                        color: Colors.white,
                        barWidth: 3,
                        dotData: const FlDotData(show: false),
                        belowBarData: BarAreaData(show: false),
                      ),
                    ],
                    extraLinesData: const ExtraLinesData(extraLinesOnTop: true, horizontalLines: []),
                  ),
                ),
              ),
              if (points.isNotEmpty)
                ...points.map((spot) {
                  const double circleDiameter = 32.0;
                  const double circleRadius = circleDiameter / 2;
                  final usableWidth = chartWidth - (2 * circleRadius);
                  final left = circleRadius + ((spot.x - minX) / (maxX - minX)) * usableWidth;
                  const double basePadding = verticalPadding;
                  const usableHeight = chartHeight - (2 * basePadding) - (2 * circleRadius);
                  final yRatio = (spot.y - minY) / (maxY - minY);
                  final top = basePadding + (1 - yRatio) * usableHeight;
                  return Positioned(
                    left: left - circleRadius,
                    top: top - circleRadius,
                    child: Container(
                      width: circleDiameter,
                      height: circleDiameter,
                      decoration: BoxDecoration(
                        color: Colors.black,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${spot.y.toInt()}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}
