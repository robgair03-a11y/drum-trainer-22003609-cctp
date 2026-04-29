import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drum_trainer/core/stats_service.dart';
import 'dart:convert';
import 'package:drum_trainer/core/sfx_manager.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // Removed profile name + edit UI

  int _points = 0;
  double _totalPracticeMinutes = 0.0;
  String _bestRudimentName = '—';
  int _bestRudimentBpm = 0;
  String _worstRudimentName = '—';
  int _worstRudimentBpm = 0;

  // Local copy of rudiment names (matches LibraryPage ordering)
  static const List<String> _allRudiments = [
    'Single Stroke Roll',
    'Triplets',
    'Single Stroke Four',
    'Single Stroke Seven',
    'Double Stroke Roll',
    'Triple Stroke Roll',
    'Six Stroke Roll',
    'Single Paradiddle',
    'Single Paradiddle-diddle',
    'Double Paradiddle',
    'Triple Paradiddle',
    'Flam',
    'Flam Triplets',
    'Flam Tap',
    'Flamacue',
    'Flam Paradiddle',
    'Pataflafla',
    'Swiss Army Triplet',
    'Drag',
    'Drag Tap',
    'Ratamacue',
  ];

  @override
  void initState() {
    super.initState();
    _syncFromStats();
    _loadBestWorst();
    StatsService.instance.addListener(_syncFromStats);
  }

  @override
  void dispose() {
    StatsService.instance.removeListener(_syncFromStats);
    super.dispose();
  }


  void _syncFromStats() {
    final s = StatsService.instance.stats;
    setState(() {
      _points = s.accountPoints;
      _totalPracticeMinutes = s.totalPracticeMinutes;
    });
  }

  // profile name persistence removed

  Future<void> _loadBestWorst() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final bestString = prefs.getString('rudiment_personal_best');
      if (bestString == null) {
        setState(() {
          _bestRudimentName = '—';
          _bestRudimentBpm = 0;
          _worstRudimentName = '—';
          _worstRudimentBpm = 0;
        });
        return;
      }
      final Map<String, dynamic> map = (bestString.isNotEmpty) ? Map<String, dynamic>.from(jsonDecode(bestString) as Map) : {};
      if (map.isEmpty) {
        setState(() {
          _bestRudimentName = '—';
          _bestRudimentBpm = 0;
          _worstRudimentName = '—';
          _worstRudimentBpm = 0;
        });
        return;
      }

      int? bestIdx;
      int? worstIdx;
      int? bestVal;
      int? worstVal;

      map.forEach((k, v) {
        final idx = int.tryParse(k);
        if (idx == null) return;
        final val = (v as num).toInt();
        if (bestVal == null || val > bestVal!) {
          bestVal = val;
          bestIdx = idx;
        }
        if (worstVal == null || val < worstVal!) {
          worstVal = val;
          worstIdx = idx;
        }
      });

      setState(() {
        if (bestIdx != null && bestIdx! >= 0 && bestIdx! < _allRudiments.length) {
          _bestRudimentName = _allRudiments[bestIdx!];
          _bestRudimentBpm = bestVal ?? 0;
        } else {
          _bestRudimentName = '—';
          _bestRudimentBpm = 0;
        }

        if (worstIdx != null && worstIdx! >= 0 && worstIdx! < _allRudiments.length) {
          _worstRudimentName = _allRudiments[worstIdx!];
          _worstRudimentBpm = worstVal ?? 0;
        } else {
          _worstRudimentName = '—';
          _worstRudimentBpm = 0;
        }
      });
    } catch (e) {
      // ignore and keep defaults
    }
  }

  String _formatPractice(double minutes) {
    final int total = minutes.round();
    if (total < 60) return '${total}m';
    final h = total ~/ 60;
    final m = total % 60;
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  Widget _statBox({required Widget icon, required String label, required String value, TextStyle? valueStyle, Widget? valueWidget}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            icon,
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          valueWidget ?? Text(value, style: valueStyle ?? const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111113),
      appBar: AppBar(
        backgroundColor: const Color(0xFF111113),
        elevation: 0,
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Reset points (dev)',
            onPressed: () async {
              try {
                SfxManager.instance.playAsset('assets/sfx/save.mp3');
              } catch (_) {}
              try {
                await StatsService.instance.resetAccountPoints();
              } catch (_) {}
            },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: '+200 points (dev)',
            onPressed: () async {
              try {
                SfxManager.instance.playAsset('assets/sfx/save.mp3');
              } catch (_) {}
              try {
                await StatsService.instance.addAccountPoints(200);
              } catch (_) {}
            },
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 56,
                        backgroundColor: Colors.grey.shade900,
                        child: const Icon(Icons.person, color: Colors.white54, size: 48),
                      ),
                      // edit badge removed
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const SizedBox.shrink(),

                const SizedBox(height: 28),

                //total time practiced + points row
                Row(
                  children: [
                    Expanded(
                      child: _statBox(
                        icon: const Icon(Icons.timer, color: Colors.white70, size: 20),
                        label: 'Total Time Practiced',
                        value: _formatPractice(_totalPracticeMinutes),
                        valueWidget: Text(_formatPractice(_totalPracticeMinutes), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _statBox(
                        icon: const Icon(Icons.auto_awesome, color: Color(0xFF66D9F8), size: 20),
                        label: 'Lifetime Points',
                        value: '$_points',
                        valueWidget: Text('$_points', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // best / worst rudiment row
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _statBox(
                          icon: const Icon(Icons.emoji_events, color: Colors.amber, size: 20),
                          label: 'Best Rudiment',
                          value: '$_bestRudimentName — ${_bestRudimentBpm > 0 ? '$_bestRudimentBpm BPM' : '—'}',
                          valueStyle: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
                          valueWidget: Text('$_bestRudimentName — ${_bestRudimentBpm > 0 ? '$_bestRudimentBpm BPM' : '—'}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _statBox(
                          icon: const Icon(Icons.trending_down, color: Colors.redAccent, size: 20),
                          label: 'Worst Rudiment',
                          value: '$_worstRudimentName — ${_worstRudimentBpm > 0 ? '$_worstRudimentBpm BPM' : '—'}',
                          valueStyle: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
                          valueWidget: Text('$_worstRudimentName — ${_worstRudimentBpm > 0 ? '$_worstRudimentBpm BPM' : '—'}', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                const SizedBox(height: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
