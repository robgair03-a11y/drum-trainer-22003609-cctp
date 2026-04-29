import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:drum_trainer/core/met_voice.dart';
import 'package:drum_trainer/core/stats_service.dart';
import 'package:drum_trainer/core/sfx_manager.dart';
import '../end_session.dart';


// Result for the setup sheet
class _WarmupSetupResult {
  final int bpm;
  final bool startWithEighths;
  final bool dynamicBpm;
  const _WarmupSetupResult({required this.bpm, required this.startWithEighths, this.dynamicBpm = false});
}

class PracticeSessionParadiddlesPage extends StatefulWidget {
  final int mode; // 1 = mini warmup (THIS NO LONGER EXISTS)
  final int bpm;
  final bool startWithEighths; // kept for compatibility (ignored now)
  const PracticeSessionParadiddlesPage({
    super.key,
    required this.mode,
    required this.bpm,
    this.startWithEighths = false,
  });

  @override
  State<PracticeSessionParadiddlesPage> createState() => _PracticeSessionParadiddlesPageState();
}

class _PracticeSessionParadiddlesPageState extends State<PracticeSessionParadiddlesPage>
  with TickerProviderStateMixin {
  bool _ready = false;
  bool _countdownActive = false;
  int _countdown = 5;
  Timer? _countdownTimer;
  Timer? _metronomeTimer;
  final MidiPro _midiPro = MidiPro();
  int? _soundfontId;

  // Active BPM (from setup sheet; defaults to widget.bpm)
  late int _activeBpm;

  // Single-rudiment (paradiddle) flow — multi-phase scheduling removed

  // Subdivision cycle: 4 bars of 8ths -> 4 bars of 16ths (loop)
  bool _eighthsMode = true;       // true = 8th notes, false = 16th notes

  // Guide stepping derived from 16th ticks
  int _tick16 = 0;                // increments every 16th
  int _guideIdx = 0;              // 0..3 guide index for active stick box
  int _paraIdx = 0;               // 0..7 for paradiddle active box

  int _step = 0; // 0-3 for 16th notes
  int _beatInBar = 1; // 1..4 simple beat counter
  int _displayBeat = 1; // shown in UI, matches the beat that just clicked

  // Square voice notes (same mapping as Metronome page uses for Square)
  MetVoice _selectedVoice = MetVoice.square; // default

  // Stick patterns (paradiddle active)
  static const List<String> _paradiddleTop = ['R', 'L', 'R', 'R'];          // RLRR
  static const List<String> _paradiddleBottom = ['L', 'R', 'L', 'L'];       // LRLL

  late AnimationController _circleController;
  late AnimationController _chevronController;
  final Duration _practiceDuration = const Duration(minutes: 1, seconds: 30);
  late Duration _remainingTime;
  Timer? _practiceTimer;
  bool _dynamicBpmEnabled = false;
  Timer? _dynamicBpmTimer;

  final bool _sessionOver = false;

  // Phase scheduling removed (unused)

  @override
  void initState() {
    super.initState();
    _activeBpm = widget.bpm;
    _loadSoundFont();
    _loadSelectedVoice();
    _circleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    _chevronController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _remainingTime = _practiceDuration;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.mode == 1) {
        _showWarmupSetupSheet();
      } else {
        _startCountdown();
      }
    });
  }

  Future<void> _loadSoundFont() async {
    try {
      _soundfontId = await _midiPro.loadSoundfont(
        path: "assets/ClickSquare-1.sf2",
        bank: 0,
        program: 0,
      );
    } catch (e) {
      debugPrint('Error loading soundfont: $e');
    }
  }

  Future<void> _showWarmupSetupSheet() async {
    int tempBpm = _activeBpm;
    bool startWithEighthsSel = false; // default: 16ths first
    bool dynamicBpmSel = false; // Dynamic BPM toggle

    final result = await showModalBottomSheet<_WarmupSetupResult>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      isDismissible: false,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 0.94,
          child: Material(
            color: const Color(0xFF121214),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                final int previewPoints = ((startWithEighthsSel ? 1.2 : 1.6) * tempBpm).round() + (dynamicBpmSel ? 75 : 0);
                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.whatshot, color: Colors.white, size: 22),
                                const SizedBox(width: 8),
                                const Expanded(
                                      child: Text(
                                        'Single Paradiddle',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 18,
                                        ),
                                      ),
                                    ),
                                IconButton(
                                  onPressed: () => Navigator.of(context).pop(),
                                  tooltip: 'Close',
                                  icon: const Icon(Icons.close, color: Colors.white, size: 22),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: Colors.white.withOpacity(0.12)),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.timer, color: Colors.white70, size: 18),
                                      SizedBox(width: 8),
                                      Text(
                                        '1:30',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: const Color(0xFF66D9F8).withOpacity(0.9), width: 1.2),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.auto_awesome, color: Color(0xFF66D9F8), size: 16),
                                      const SizedBox(width: 8),
                                      Text(
                                        '+$previewPoints Points',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset('assets/notationpng/single_paradiddle_8th.png', height: 72, fit: BoxFit.contain),
                                  const SizedBox(height: 12),
                                  Image.asset('assets/notationpng/single_paradiddle_16th.png', height: 72, fit: BoxFit.contain),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Subdivision:',
                              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 10),
                            CupertinoSlidingSegmentedControl<int>(
                              groupValue: startWithEighthsSel ? 8 : 16,
                              thumbColor: Colors.white,
                              backgroundColor: Colors.white.withOpacity(0.08),
                              children: {
                                16: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  child: Text(
                                    '16th notes',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: (startWithEighthsSel ? 8 : 16) == 16 ? Colors.black : Colors.white70,
                                    ),
                                  ),
                                ),
                                8: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  child: Text(
                                    '8th notes',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: (startWithEighthsSel ? 8 : 16) == 8 ? Colors.black : Colors.white70,
                                    ),
                                  ),
                                ),
                              },
                              onValueChanged: (val) {
                                if (val == null) return;
                                SfxManager.instance.playAsset('assets/sfx/save.mp3');
                                setSheetState(() => startWithEighthsSel = (val == 8));
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Select Your BPM:',
                              style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 120,
                              child: CupertinoPicker(
                                scrollController: FixedExtentScrollController(
                                  initialItem: ((tempBpm - 50) ~/ 10).clamp(0, 25),
                                ),
                                itemExtent: 36,
                                backgroundColor: Colors.transparent,
                                onSelectedItemChanged: (int index) {
                                  setSheetState(() {
                                    tempBpm = 50 + (index * 10);
                                  });
                                },
                                children: List.generate(26, (index) {
                                  final bpm = 50 + (index * 10);
                                  final color = bpm >= 250 ? Colors.red : (bpm >= 200 ? Colors.amber : Colors.white);
                                  return Center(
                                    child: Text(
                                      '$bpm BPM',
                                      style: TextStyle(fontSize: 20, color: color, fontWeight: FontWeight.bold),
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Dynamic BPM Mode',
                                    style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Increment the BPM by 5 every 30 secs',
                                    style: TextStyle(color: Colors.white70, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: dynamicBpmSel,
                              onChanged: (v) {
                                SfxManager.instance.playAsset('assets/sfx/save.mp3');
                                setSheetState(() => dynamicBpmSel = v);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
                      child: SwipeToStartSingles(
                        label: 'Swipe to start',
                        onComplete: () {
                          Navigator.of(context).pop(
                            _WarmupSetupResult(
                              bpm: tempBpm,
                              startWithEighths: startWithEighthsSel,
                              dynamicBpm: dynamicBpmSel,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );

    if (!mounted) return;
    if (result == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _activeBpm = result.bpm;
      _eighthsMode = result.startWithEighths;
      _dynamicBpmEnabled = result.dynamicBpm;
    });
    _startCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _metronomeTimer?.cancel();
    _practiceTimer?.cancel();
    _dynamicBpmTimer?.cancel();
    _circleController.dispose();
    _chevronController.dispose();
    super.dispose();
  }

  // Phase helpers removed; single-rudiment paradiddle flow only

  void _startCountdown() {
    setState(() {
      _countdownActive = true;
      _countdown = 5;
      _remainingTime = _practiceDuration;
      _beatInBar = 1;
      _displayBeat = 1;
      _tick16 = 0;
      _guideIdx = 0;
      _paraIdx = 0;
    });
    _circleController.forward(from: 0);

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _countdown--;
      });
      if (_countdown <= 0) {
        t.cancel();
        if (!mounted) return;
        setState(() {
          _countdownActive = false;
          _ready = true;
        });
        _startSession();
        _startPracticeTimer();
      }
    });
  }

  void _startPracticeTimer() {
    _practiceTimer?.cancel();
    _practiceTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingTime.inSeconds > 0) {
        setState(() {
          _remainingTime -= const Duration(seconds: 1);
        });
      } else {
        timer.cancel();
        _metronomeTimer?.cancel();
        _navigateToEndSession();
      }
    });
  }

  void _navigateToEndSession() {
    _metronomeTimer?.cancel();
    _practiceTimer?.cancel();
    _dynamicBpmTimer?.cancel();
    // Compute points: base = selected BPM
    final double base = _activeBpm.toDouble();
    final double multiplier = _eighthsMode ? 1.2 : 1.6;
    int points = (base * multiplier).round();
    if (_dynamicBpmEnabled) points += 75;
    const xp = 0;
    if (points > 0) {
      try {
        SharedPreferences.getInstance().then((prefs) {
          prefs.setInt('last_session_awarded_points', points);
        });
      } catch (_) {}
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => EndSessionPage(points: points),
      ),
    );
  }

  void _startSession() {
    _metronomeTimer?.cancel();

    final sixteenthInterval = Duration(
      milliseconds: (60000 / _activeBpm / 4).round(),
    );

    // Phase scheduling removed; single-rudiddle flow only

    _step = 0;
    _beatInBar = 1;
    _displayBeat = 1;
    _tick16 = 0;
    _guideIdx = 0;
    _paraIdx = 0;

    // start metronome using helper so we can reschedule when BPM changes
    _startMetronomeTimer();

    // start dynamic BPM booster if enabled
    if (_dynamicBpmEnabled) {
      _dynamicBpmTimer?.cancel();
      _dynamicBpmTimer = Timer.periodic(const Duration(seconds: 30), (t) {
        if (!mounted) return;
        setState(() {
          _activeBpm += 5;
        });
        // reschedule metronome with new BPM
        _startMetronomeTimer();
      });
    }
  }

  void _startMetronomeTimer() {
    _metronomeTimer?.cancel();
    final sixteenthInterval = Duration(
      milliseconds: (60000 / _activeBpm / 4).round(),
    );
    _metronomeTimer = Timer.periodic(sixteenthInterval, _onMetronomeTick);
  }

  void _onMetronomeTick(Timer timer) {
    final isDownSubdivision = _step == 0;
    final currentBeat = _beatInBar;

    if (isDownSubdivision) {
      _playMetronomeClick(accent: currentBeat == 1);
    }

    final strokeCount = _eighthsMode ? (_tick16 ~/ 2) : _tick16;
    final newGuideIdx = strokeCount % 4;
    final newParaIdx = strokeCount % 8;

    final nextBeat = isDownSubdivision ? (currentBeat == 4 ? 1 : currentBeat + 1) : currentBeat;
    final barWrap = isDownSubdivision && nextBeat == 1;

    // Phase scheduling removed; no scheduled phase changes to apply

    setState(() {
      if (isDownSubdivision) _displayBeat = currentBeat;
      _guideIdx = newGuideIdx;
      _paraIdx = newParaIdx;
      _step = (_step + 1) % 4;
      _tick16 += 1;
      if (isDownSubdivision) {
        _beatInBar = nextBeat;
      }
    });
  }

  void _playMetronomeClick({bool accent = false}) {
    if (_soundfontId == null) return;
    final notes = kVoiceNotes[_selectedVoice] ?? kVoiceNotes[MetVoice.square]!;
    _midiPro.playNote(
      sfId: _soundfontId!,
      channel: 0,
      key: accent ? notes.hi : notes.lo,
      velocity: 127,
    );
  }

  Future<void> _loadSelectedVoice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final idx = prefs.getInt(kVoicePrefKey);
      if (idx != null) {
        if (idx >= 0 && idx < MetVoice.values.length) {
          setState(() => _selectedVoice = MetVoice.values[idx]);
        } else {
          setState(() => _selectedVoice = MetVoice.square);
        }
      }
    } catch (e) {
      debugPrint('Voice load error: $e');
    }
  }

  static const double _stickBoxSize = 48;
  Widget _buildStickBox({
    required bool isActive,
    required bool isL,
    required String label,
  }) {
    final Color baseBg = isL ? Colors.grey.shade900 : Colors.grey.shade800;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      width: _stickBoxSize,
      height: _stickBoxSize,
      decoration: BoxDecoration(
        color: baseBg,
        borderRadius: BorderRadius.circular(12),
        border: isActive
            ? Border.all(color: Colors.white.withOpacity(0.9), width: 2)
            : null,
        boxShadow: isActive
            ? [BoxShadow(color: Colors.white.withOpacity(0.16), blurRadius: 14, spreadRadius: 1)]
            : [],
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          color: isActive ? Colors.white : Colors.white54,
          fontWeight: FontWeight.bold,
          fontSize: 22,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111113),
      body: Stack(
        children: [
          if (_sessionOver)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_outline, color: Colors.white, size: 56),
                  const SizedBox(height: 16),
                  const Text(
                    'Session Complete',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Time Practiced: ${_formatDuration(_practiceDuration)}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            )
          else
            Column(
              children: [
                const SizedBox(height: 24),
                Expanded(
                  child: _NonScrollableSessionArea(
                    ready: _ready,
                    sessionOver: false,
                    countdownActive: _countdownActive,
                    statusTop: MediaQuery.of(context).padding.top + 16,
                    child: _buildSessionContent(),
                  ),
                ),
              ],
            ),
          if (_ready && !_sessionOver)
            Positioned(
              top: MediaQuery.of(context).padding.top + 16,
              left: 24,
              right: 24,
              child: SizedBox(
                height: 28,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'BPM: $_activeBpm',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.center,
                      child: Text(
                        'Beat: $_displayBeat',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer, color: Colors.white, size: 22),
                          const SizedBox(width: 6),
                          Text(
                            '${_remainingTime.inMinutes.remainder(60).toString().padLeft(2, '0')}:${(_remainingTime.inSeconds.remainder(60)).toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          if (kDebugMode) ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Dev: End Now',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: const Icon(Icons.fast_forward, color: Colors.white, size: 20),
                              onPressed: _navigateToEndSession,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (_ready && !_sessionOver)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final confirm = await _confirmEndEarly();
                        if (!confirm) return;
                        _metronomeTimer?.cancel();
                        _practiceTimer?.cancel();
                        if (mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.close,
                        color: Colors.black,
                        size: 22,
                      ),
                      label: const Text(
                        'End Practice',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (_sessionOver)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (widget.mode == 1) {
                          final svc = StatsService.instance;
                          if (!svc.isReady) {
                            try { await svc.init(); } catch (_) {}
                          }
                          await svc.addPractice(_practiceDuration);
                          // removed addTodayProgress (obsolete)
                        }
                        Navigator.of(context).popUntil((route) => route.isFirst);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Okay',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) {
      return '${twoDigits(hours)}:${twoDigits(minutes)}:${twoDigits(seconds)}';
    } else {
      return '${twoDigits(minutes)}:${twoDigits(seconds)}';
    }
  }

  Widget _buildSessionContent() {
    if (_countdownActive) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _circleController,
              builder: (context, _) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: CircularProgressIndicator(
                        value: 1 - _circleController.value,
                        strokeWidth: 10,
                        backgroundColor: Colors.grey.shade900,
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    Text(
                      '${_countdown > 0 ? _countdown : "Go!"}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 48,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            const Text(
              "Don't forget to grab your practice pad and sticks",
              style: TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    if (!_ready) {
      return const Center(
        child: SizedBox(
          width: 280,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.sports_handball, color: Colors.tealAccent, size: 48),
              SizedBox(height: 18),
              Text(
                'Get your practice pad and sticks ready!',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final assetPath = _eighthsMode ? 'assets/notationpng/single_paradiddle_8th.png' : 'assets/notationpng/single_paradiddle_16th.png';
    final label = 'Single Paradiddle – ${_eighthsMode ? '8th' : '16th'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Currently Playing: ',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          letterSpacing: 0.2,
                        ),
                      ),
                      TextSpan(
                        text: label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Image.asset(
                    assetPath,
                    height: 110,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 16),
                        // Paradiddle layout (always shown for this file)
                        Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(4, (i) {
                                final isL = _paradiddleTop[i] == 'L';
                                final isActive = (_paraIdx < 4) && (_paraIdx == i);
                                return _buildStickBox(isActive: isActive, isL: isL, label: _paradiddleTop[i]);
                              }),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(4, (i) {
                                final isL = _paradiddleBottom[i] == 'L';
                                final isActive = (_paraIdx >= 4) && (_paraIdx - 4 == i);
                                return _buildStickBox(isActive: isActive, isL: isL, label: _paradiddleBottom[i]);
                              }),
                            ),
                          ],
                        ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 24),

        const SizedBox(height: 140),
      ],
    );
  }

  Future<bool> _confirmEndEarly() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'End Practice Early?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Ending early will not count the session in your statistics or daily streak.',
          style: TextStyle(color: Colors.white70, height: 1.3),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('End Now'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

void navigateToPracticeSessionParadiddles(BuildContext context, int selectedBpm) {
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PracticeSessionParadiddlesPage(mode: 1, bpm: selectedBpm),
    ),
  );
}

class SwipeToStartSingles extends StatefulWidget {
  final String label;
  final VoidCallback onComplete;
  const SwipeToStartSingles({super.key, required this.label, required this.onComplete});
  @override
  State<SwipeToStartSingles> createState() => _SwipeToStartSinglesState();
}

class _SwipeToStartSinglesState extends State<SwipeToStartSingles> with TickerProviderStateMixin {
  late AnimationController _resetController;
  late AnimationController _hintController;
  double _dragX = 0.0;
  bool _completed = false;

  static const double _trackHeight = 64.0;
  static const double _knobHeight = 56.0;
  static const double _knobWidth = 96.0;
  static const double _radius = 24.0;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController(vsync: this, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        setState(() {
          _dragX = _dragX * _resetController.value;
        });
      });
    _hintController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat();
  }

  @override
  void dispose() {
    _resetController.dispose();
    _hintController.dispose();
    super.dispose();
  }

  void _animateBack() {
    _resetController.value = 1;
    _resetController.reverse(from: 1);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double trackWidth = constraints.maxWidth;
        final double maxOffset =
            (trackWidth - _knobWidth).clamp(0, double.infinity).toDouble();
        final double progress =
            maxOffset == 0 ? 0 : (_dragX / maxOffset).clamp(0.0, 1.0);

        return SizedBox(
          width: double.infinity,
          height: _trackHeight,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: _trackHeight,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(_radius),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
              ),
              IgnorePointer(
                child: Center(
                  child: Opacity(
                    opacity: (1.0 - progress).clamp(0.0, 1.0),
                    child: Text(
                      widget.label,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _dragX,
                child: GestureDetector(
                  onHorizontalDragStart: (_) => _resetController.stop(),
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragX =
                          (_dragX + details.delta.dx).clamp(0.0, maxOffset).toDouble();
                    });
                  },
                  onHorizontalDragEnd: (_) {
                    if (progress >= 0.85) {
                      _completed = true;
                      _hintController.stop();
                      SfxManager.instance.playAsset('assets/sfx/save.mp3');
                      widget.onComplete();
                    } else {
                      _animateBack();
                    }
                  },
                  child: Container(
                    width: _knobWidth,
                    height: _knobHeight,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(_knobHeight / 2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.25),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.chevron_right, color: Colors.black, size: 28),
                  ),
                ),
              ),
              if (!_completed && progress < 0.01)
                Positioned(
                  right: 12,
                  top: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _hintController,
                      builder: (context, _) {
                        Widget arrow(int i) {
                          final t = (_hintController.value + i * 0.2) % 1.0;
                          final opacity = 0.2 + (t < 0.5 ? t * 1.6 : (1 - t) * 1.6);
                          final dx = (t - 0.5) * 10;
                          return Transform.translate(
                            offset: Offset(dx, 0),
                            child: Icon(
                              Icons.chevron_right,
                              color: Colors.white.withOpacity(opacity.clamp(0.2, 0.8)),
                              size: 20,
                            ),
                          );
                        }
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            arrow(0),
                            const SizedBox(width: 2),
                            arrow(1),
                            const SizedBox(width: 2),
                            arrow(2),
                          ],
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NonScrollableSessionArea extends StatelessWidget {
  final bool ready;
  final bool sessionOver;
  final bool countdownActive;
  final double statusTop;
  final Widget child;

  const _NonScrollableSessionArea({
    required this.ready,
    required this.sessionOver,
    required this.countdownActive,
    required this.statusTop,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    const statusRowHeight = 28.0;
    const gapBelowStatus = 16.0;
    final showRunning = ready && !sessionOver && !countdownActive;
    final topPad = showRunning ? (statusTop + statusRowHeight + gapBelowStatus) : 0.0;

    return Padding(
      padding: EdgeInsets.only(top: topPad),
      child: child,
    );
  }
}
