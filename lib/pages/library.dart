// ignore_for_file: deprecated_member_use

import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'dart:async'; // for Timer
import 'PBhistory.dart';
import 'practice sessions/practice_session_singles.dart';
import 'practice sessions/practice_session_doubles.dart';
import 'practice sessions/practice_session_paradiddles.dart.dart' as paradiddle;
import 'package:drum_trainer/core/sfx_manager.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with TickerProviderStateMixin {

  final Map<int, int> _rudimentPersonalBest = {};
  final Map<int, List<int>> _rudimentBpmHistory = {};

  //ordered list (used for indexing/persistence)
  static const List<String> _allRudiments = [
    // Rolls
    'Single Stroke Roll',
    'Triplets',
    'Single Stroke Four',
    'Single Stroke Seven',
    'Double Stroke Roll',
    'Triple Stroke Roll',
    'Six Stroke Roll',
    // Paradiddles
    'Single Paradiddle',
    'Single Paradiddle-diddle',
    'Double Paradiddle',
    'Triple Paradiddle',
    // Flams
    'Flam',
    'Flam Triplets',
    'Flam Tap',
    'Flamacue',
    'Flam Paradiddle',
    'Pataflafla',
    'Swiss Army Triplet',
    // Drags
    'Drag',
    'Drag Tap',
    'Ratamacue',
  ];

  static const Map<String, List<String>> _sectionsMap = {
    'Rolls': [
      'Single Stroke Roll',
      'Triplets',
      'Single Stroke Four',
      'Single Stroke Seven',
      'Double Stroke Roll',
      'Triple Stroke Roll',
      'Six Stroke Roll',
    ],
    'Paradiddles': [
      'Single Paradiddle',
      'Single Paradiddle-diddle',
      'Double Paradiddle',
      'Triple Paradiddle',
    ],
    'Flams': [
      'Flam',
      'Flam Triplets',
      'Flam Tap',
      'Flamacue',
      'Flam Paradiddle',
      'Pataflafla',
      'Swiss Army Triplet',
    ],
    'Drags': [
      'Drag',
      'Drag Tap',
      'Ratamacue',
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadPersonalBest();
  }
  

  @override
  void deactivate() {
    super.deactivate();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _savePersonalBest() async {
    final prefs = await SharedPreferences.getInstance();
    final map = _rudimentPersonalBest.map((k, v) => MapEntry(k.toString(), v));
    prefs.setString('rudiment_personal_best', jsonEncode(map));

    // Save history for each rudiment
    for (final entry in _rudimentPersonalBest.entries) {
      final key = 'rudiment_bpm_history_${entry.key}';
      List<int> history = _rudimentBpmHistory[entry.key] ?? [];
      if (history.isEmpty || history.last != entry.value) {
        history.add(entry.value);
        if (history.length > 6) history = history.sublist(history.length - 6);
        prefs.setString(key, jsonEncode(history));
        _rudimentBpmHistory[entry.key] = history;
      }
    }
  }

  Future<void> _loadPersonalBest() async {
    final prefs = await SharedPreferences.getInstance();
    final bestString = prefs.getString('rudiment_personal_best');
    if (bestString != null) {
      final map = jsonDecode(bestString) as Map<String, dynamic>;
      setState(() {
        _rudimentPersonalBest.clear();
        map.forEach((k, v) {
          _rudimentPersonalBest[int.parse(k)] = v as int;
        });
      });
    }
    // Load history for each rudiment (match new total)
    for (int i = 0; i < _allRudiments.length; i++) {
      final key = 'rudiment_bpm_history_$i';
      final historyString = prefs.getString(key);
      if (historyString != null) {
        final historyList = (jsonDecode(historyString) as List).map((e) => e as int).toList();
        _rudimentBpmHistory[i] = historyList;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Build a flat list of entries: section headers and items with stable indices
    final List<Map<String, dynamic>> entries = [];
    int runningIndex = 0;
    const sectionOrder = ['Rolls', 'Paradiddles', 'Flams', 'Drags'];
    for (final section in sectionOrder) {
      entries.add({'type': 'header', 'title': section});
      for (final name in _sectionsMap[section]!) {
        // runningIndex matches _allRudiments order
        entries.add({'type': 'item', 'title': name, 'ri': runningIndex, 'section': section});
        runningIndex++;
      }
    }

    return Container(
      color: Colors.black, // page background
      child: SafeArea(
        top: true,
        bottom: false,
        child: MediaQuery.removePadding(
          context: context,
          removeTop: false,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            itemCount: entries.length + 1, // +1 for page header row
            itemBuilder: (context, idx) {
              // 0 = page header with title + settings
              if (idx == 0) {
                return Padding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.of(context).padding.top * 0.20,
                    bottom: 8,
                    left: 16,
                    right: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text(
                                  'Rudiment Library',
                                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'View rudiment notation and tutorials. Set your personal confortable BPM for each and track improvement.',
                                  style: TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                );
              }

              // After header: section headings and items
              final entry = entries[idx - 1];
              if (entry['type'] == 'header') {
                final String sectionTitle = entry['title'] as String;
                final Color sectionColor = outlineColorForSection(sectionTitle);
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sectionColor.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: sectionColor.withOpacity(0.35), width: 1),
                      ),
                      child: Text(
                        sectionTitle,
                        style: TextStyle(
                          color: sectionColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                );
              }

              final int ri = entry['ri'] as int;
              final String title = entry['title'] as String;
              final String section = entry['section'] as String;
              final Color borderColor = outlineColorForSection(section);

              return _AnimatedLibraryListItem(
                title: title,
                expanded: false,
                 onView: () async {
                   try {
                     SfxManager.instance.playAsset('assets/sfx/open.mp3');
                   } catch (_) {}
                   await Navigator.of(context).push(
                     MaterialPageRoute(
                       fullscreenDialog: true,
                       builder: (_) => RudimentDetailPage(
                         title: title,
                         rudimentIndex: ri,
                         initialPersonalBest: _rudimentPersonalBest[ri] ?? 80,
                         initialHistory: _rudimentBpmHistory[ri] ?? const [],
                         onSavePersonalBest: (newPB) async {
                           setState(() {
                             _rudimentPersonalBest[ri] = newPB;
                           });
                           await _savePersonalBest();
                           return _rudimentBpmHistory[ri] ?? [];
                         },
                       ),
                     ),
                   );
                 },
                personalBest: _rudimentPersonalBest[ri] ?? 80,
                borderColor: borderColor, // used for the title pill color
              );
            },
          ),
        ),
      ),
    );
  }
}

// Section outline color helper
Color outlineColorForSection(String section) {
  switch (section) {
    case 'Rolls':
      return const Color(0xFF8B5CF6); // premium violet
    case 'Paradiddles':
      return const Color(0xFF3B82F6); // premium blue
    case 'Flams':
      return const Color(0xFFF59E0B); // premium gold/amber
    case 'Drags':
      return const Color(0xFF10B981); // premium emerald
    default:
      return Colors.grey; // fallback
  }
}

class _AnimatedLibraryListItem extends StatelessWidget {
  final String title;
  final bool expanded;
  final VoidCallback onView;
  final int? personalBest;
  final Color borderColor;

  const _AnimatedLibraryListItem({
    required this.title,
    required this.expanded,
    required this.onView,
    this.personalBest,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onView,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        margin: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          borderRadius: BorderRadius.circular(10),
          // clearer white outline
          border: Border.all(color: Colors.white.withOpacity(0.36), width: 1.7),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 10,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        // Clip + Stack avoids CrossAxisAlignment.stretch issues in ListView items
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            children: [
              // Left colored strip
              Positioned(
                top: 0,
                bottom: 0,
                left: 0,
                child: Container(width: 5, color: borderColor),
              ),
              // Main content
              Padding(
                // add left inset so text doesn’t overlap the strip
                padding: const EdgeInsets.fromLTRB(16 + 6, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Plain white title
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        letterSpacing: 0.2,
                      ),
                    ),

                    // My BPM pill (when collapsed)
                    if (!expanded && personalBest != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: Colors.white.withOpacity(0.10)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      const TextSpan(
                                        text: 'My BPM: ',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '$personalBest',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // confidence display removed
                              ],
                            ),
                          ),
                        ),
                      ),

                    // expanded content
                    AnimatedCrossFade(
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 80,
                                    height: 56,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade700,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Center(
                                      child: Icon(Icons.image, color: Colors.white54, size: 32),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  ElevatedButton.icon(
                                    onPressed: () {},
                                    icon: const Icon(Icons.play_arrow),
                                    label: const Text('Play Tutorial'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: Colors.grey.shade900,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      textStyle: const TextStyle(fontWeight: FontWeight.bold),
                                      elevation: 0,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Example details for "$title".',
                                style: TextStyle(color: Colors.grey.shade300),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      crossFadeState: expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                      duration: const Duration(milliseconds: 250),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RudimentDetailPage extends StatefulWidget {
  final String title;
  final int initialPersonalBest;
  final List<int> initialHistory;
  final int? rudimentIndex;
  final Future<List<int>> Function(int newPersonalBest) onSavePersonalBest;

  const RudimentDetailPage({
    super.key,
    required this.title,
    required this.initialPersonalBest,
    required this.initialHistory,
    this.rudimentIndex,
    required this.onSavePersonalBest,
  });

  @override
  State<RudimentDetailPage> createState() => _RudimentDetailPageState();
}

class _RudimentDetailPageState extends State<RudimentDetailPage> {
  late int _localPersonalBest;
  late List<int> _localHistory;

  @override
  void initState() {
    super.initState();
    _localPersonalBest = widget.initialPersonalBest;
    _localHistory = List<int>.from(widget.initialHistory);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1C),
      body: SafeArea(
       top: true,   // only the iOS notch area
       bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
             // Non-scrollable content; ensure items have fixed/compact heights
             Expanded(
               child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header row: title only
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 20, // a bit bigger
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const SizedBox(height: 26),

                      // Personal Best panel (migrated)
                      RudimentPersonalBestPanel(
                        rudimentIndex: widget.rudimentIndex,
                        initialPersonalBest: _localPersonalBest,
                        initialHistory: _localHistory,
                        onSavePersonalBest: widget.onSavePersonalBest,
                      ),
                      const Spacer(), // push save button to bottom without scrolling
                    ],
               ),
             ),
 
              const SizedBox(height: 8),

              // Pinned single-stroke quick-start (only for Single Stroke Roll)
              if (widget.title == 'Single Stroke Roll')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        try {
                          SfxManager.instance.playAsset('assets/sfx/save.mp3');
                        } catch (_) {}
                        navigateToPracticeSessionSingles(context, _localPersonalBest);
                      },
                      icon: const Icon(Icons.fitness_center, color: Colors.black),
                      label: const Text(
                        'Single Stroke Practice',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
              
                // Pinned paradiddle quick-start (only for Single Paradiddle)
                if (widget.title == 'Single Paradiddle')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          try {
                            SfxManager.instance.playAsset('assets/sfx/save.mp3');
                          } catch (_) {}
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => paradiddle.PracticeSessionParadiddlesPage(mode: 1, bpm: _localPersonalBest),
                            ),
                          );
                        },
                        icon: const Icon(Icons.fitness_center, color: Colors.black),
                        label: const Text(
                          'Paradiddle Practice',
                          style: TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ),

                      // Pinned double-stroke quick-start (only for Double Stroke Roll)
                    if (widget.title == 'Double Stroke Roll')
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              try {
                                SfxManager.instance.playAsset('assets/sfx/save.mp3');
                              } catch (_) {}
                              navigateToPracticeSessionDoubles(context, _localPersonalBest);
                            },
                            icon: const Icon(Icons.fitness_center, color: Colors.black),
                            label: const Text(
                              'Double Stroke Practice',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              elevation: 0,
                            ),
                          ),
                        ),
                      ),
              // save button (close)
              Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      try {
                        SfxManager.instance.playAsset('assets/sfx/save.mp3');
                      } catch (_) {}
                      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.10),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'Save',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
