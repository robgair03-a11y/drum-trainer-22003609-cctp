import 'package:flutter/material.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:drum_trainer/core/met_voice.dart';
import 'package:drum_trainer/core/stats_service.dart';

class MetronomePage extends StatefulWidget {
  const MetronomePage({super.key});

  @override
  State<MetronomePage> createState() => _MetronomePageState();
}

class _MetronomePageState extends State<MetronomePage> {
  //default bpm and state
  int _bpm = 120;
  bool _isPlaying = false;
  Timer? _timer;
  final MidiPro _midiPro = MidiPro();
  int? _soundfontId;
  bool _sfLoading = false;
  int _activeBeat = -1;
  List<bool> _accents = [true, false, false, false];
  MetVoice _selectedVoice = MetVoice.square;
  // Unlock thresholds (lifetime account points)
  static const Map<MetVoice, int> _unlockPoints = {
    MetVoice.headKnock: 500,
    MetVoice.mouthPop: 750,
    MetVoice.practicePad: 1250,
    MetVoice.tick: 2000,
    MetVoice.clock: 3500,
    MetVoice.weird: 4750,
  };
  // Single SFX channel to avoid overlaps/doubles
  final AudioPlayer _sfxPlayer = AudioPlayer();
  DateTime? _lastSfxAt;

  // Play/Stop button click sound
  static const String sfxClickPath = 'ui/mouse_click.wav';
  static const String sfxTogglePath = 'ui/toggle_1.wav';

  static const String kSf2Path = "assets/ClickSquare-1.sf2";
  // soundfont file imported 

  static const int kBeatChannel = 0;

  void _adjustBpm(int delta) {
    final next = (_bpm + delta).clamp(40, 300).toInt();
    if (next == _bpm) return;
    setState(() {
      _bpm = next;
      if (_isPlaying) {
        _startMetronome(); // Recalculate timer interval while playing
      }
    });
  }

  Widget _circleButton({
    required String label,
    required VoidCallback onTap,
    double size = 44,
    Color? bg,
    Color? fg,
    Color? borderColor,
  }) {
    final Color bgColor = bg ?? Colors.white.withOpacity(0.08);
    final Color fgColor = fg ?? Colors.white54; // match BPM subtext
    final Color brColor = borderColor ?? Colors.white30;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bgColor,
          shape: BoxShape.circle,
          border: Border.all(color: brColor, width: 1),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: fgColor,
            fontSize: size <= 36 ? 13 : 16,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadSoundfontOnce);
    Future.microtask(_loadSavedVoice);
    Future.microtask(_preloadUiSounds); // prime SFX channel
  }

  // Prime SFX channel; no BytesSource, no multiple players
  Future<void> _preloadUiSounds() async {
    try {
      await _sfxPlayer.setReleaseMode(ReleaseMode.stop);
      // Pre-attach any asset to warm up; then stop
      await _sfxPlayer.setSource(AssetSource(sfxClickPath));
      await _sfxPlayer.setVolume(0);
      await _sfxPlayer.resume();
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume(1);
    } catch (e) {
      debugPrint('UI SFX preload error: $e');
    }
  }

  // SFX play for button
  Future<void> _playSfx(String asset) async {
    // Debounce fast duplicate triggers
    final now = DateTime.now();
    if (_lastSfxAt != null && now.difference(_lastSfxAt!) < const Duration(milliseconds: 120)) {
      return;
    }
    _lastSfxAt = now;
    try {
      await _sfxPlayer.stop(); // ensure no overlap
      await _sfxPlayer.setSource(AssetSource(asset));
      await _sfxPlayer.resume();
    } catch (e) {
      debugPrint('SFX error: $e');
    }
  }


  Future<void> _loadSoundfontOnce() async {
    try {
      if (_sfLoading) return;
      _sfLoading = true;
      _soundfontId = await _midiPro.loadSoundfont(
        path: kSf2Path,
        bank: 0,
        program: 0,
      );
      debugPrint('Loaded SF2 id=$_soundfontId');
    } catch (e) {
      debugPrint('Error loading SF2: $e');
    } finally {
      _sfLoading = false;
    }
  }

  Future<void> _ensureSoundfont() async {
    if (_soundfontId != null) return;
    await _loadSoundfontOnce();
  }

  Future<void> _playNote(int note, {int velocity = 127, int channel = kBeatChannel}) async {
    await _ensureSoundfont();
    final id = _soundfontId;
    if (id == null) return;
    try {
      await _midiPro.playNote(
        sfId: id,
        channel: channel,
        key: note,
        velocity: velocity.clamp(1, 127),
      );
    } catch (e) {
      debugPrint('playNote error: $e');
    }
  }


  void _startMetronome() {
    _stopMetronome();
    if (mounted) {
      setState(() {
        _isPlaying = true;
        _activeBeat = -1;
      });
    }

    

    final beatMs = 60000 / _bpm;
    _timer = Timer.periodic(Duration(milliseconds: beatMs.round()), (timer) {
      final newBeat = (_activeBeat + 1) % 4;
      final isAccent = _accents[newBeat];
      final notes = kVoiceNotes[_selectedVoice]!;
      _playNote(isAccent ? notes.hi : notes.lo, channel: kBeatChannel, velocity: 127);
      if (mounted) {
        setState(() {
          _activeBeat = newBeat;
        });
      }
    });
  }

  void _stopMetronome() {
    _timer?.cancel();
    _timer = null;
    if (mounted) {
      setState(() {
        _isPlaying = false;
        _activeBeat = -1;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sfxPlayer.dispose();
    super.dispose();
  }

 // main UI for the page
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111113),
      body: SafeArea(
        top: true,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              // BPM display box at top
              Container(
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.10)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // each of the adjustement buttons either side of bpm display
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // -1, -5, BPM, +5, +1
                        _circleButton(
                          label: '-1',
                          onTap: () => _adjustBpm(-1),
                          size: 36,
                          bg: Colors.transparent,
                          borderColor: Colors.white24,
                          fg: Colors.white54,
                        ),
                        const SizedBox(width: 10),
                        _circleButton(
                          label: '-5',
                          onTap: () => _adjustBpm(-5),
                          size: 44,
                          bg: Colors.white.withOpacity(0.08),
                          borderColor: Colors.white30,
                          fg: Colors.white54,
                        ),
                        const SizedBox(width: 24),
                        Text(
                          '$_bpm',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 64,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 24),
                        _circleButton(
                          label: '+5',
                          onTap: () => _adjustBpm(5),
                          size: 44,
                          bg: Colors.white.withOpacity(0.08),
                          borderColor: Colors.white30,
                          fg: Colors.white54, // grey like BPM sub text
                        ),
                        const SizedBox(width: 10),
                        _circleButton(
                          label: '+1',
                          onTap: () => _adjustBpm(1),
                          size: 36,
                          bg: Colors.transparent,
                          borderColor: Colors.white24,
                          fg: Colors.white54,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'BPM',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 14,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // met voice button
              Row(
                children: [
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _openMetronomeSettings,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withOpacity(0.24)),
                      foregroundColor: Colors.white70,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.settings, size: 18),
                    label: const Text('Metronome Voice'),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // spacer pushes the play button to the bottom of screen
              const Spacer(),

              // Big circular Play/Stop button near bottom, above bottom nav
              Align(
                alignment: Alignment.center,
                child: GestureDetector(
                  onTapDown: (_) => setState(() {}),
                  onTapCancel: () => setState(() {}),
                  onTapUp: (_) => setState(() {}),
                  onTap: () async {
                    await _playSfx(sfxClickPath);
                    if (_isPlaying) {
                      _stopMetronome();
                    } else {
                      _startMetronome();
                    }
                  },
                  child: _PressablePlayStop(
                    isPlaying: _isPlaying,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadSavedVoice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final idx = prefs.getInt(kVoicePrefKey);
      if (idx != null && idx >= 0 && idx < MetVoice.values.length) {
        setState(() {
          _selectedVoice = MetVoice.values[idx];
        });
      }
    } catch (e) {
      debugPrint('load voice pref error: $e');
    }
  }

  Future<void> _saveVoice(MetVoice v) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kVoicePrefKey, v.index);
    } catch (e) {
      debugPrint('save voice pref error: $e');
    }
  }

  void _setSelectedVoice(MetVoice v) {
    setState(() => _selectedVoice = v);
    _saveVoice(v);
  }

// metronome voice selection UI page
  void _openMetronomeSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return FractionallySizedBox(
          heightFactor: 0.94,
          child: Material(
            color: const Color(0xFF1A1A1C),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Metronome Voice',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close, color: Colors.white, size: 22),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Column(
                          children: [
                            for (int i = 0; i < kVoiceDisplayOrder.length; i++)
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: i == kVoiceDisplayOrder.length - 1 ? 12 : 10,
                                ),
                                child: Builder(builder: (ctx2) {
                                  final voice = kVoiceDisplayOrder[i];
                                  final required = _unlockPoints[voice] ?? 0;
                                  final userPoints = StatsService.instance.stats.accountPoints;
                                  final locked = required > 0 && userPoints < required;

                                  if (locked) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.02),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: Colors.white.withOpacity(0.06)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(voiceIcon(voice), color: Colors.white38),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    voiceLabel(voice),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(color: Colors.white54, fontSize: 16, fontWeight: FontWeight.w600),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                const Icon(Icons.lock, color: Colors.white38, size: 18),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Row(
                                            children: [
                                              const Icon(Icons.auto_awesome, color: Color(0xFF66D9F8)),
                                              const SizedBox(width: 6),
                                              Text('$required', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  }

                                  return _VoiceToggleTile(
                                    title: voiceLabel(voice),
                                    selected: voice == _selectedVoice,
                                    icon: voiceIcon(voice),
                                    onTap: () async {
                                      await _playSfx(sfxTogglePath);
                                      _setSelectedVoice(voice);
                                    },
                                  );
                                }),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: Colors.white38, size: 16),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Metronome Voice will also be applied to practice sessions.',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Pinned Save button with safe bottom padding
                    SafeArea(
                      top: false,
                      minimum: const EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: GestureDetector(
                          onTap: () => Navigator.of(ctx).pop(),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.fromBorderSide(BorderSide(color: Colors.white.withOpacity(0.12))),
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
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}


// Animated single-select toggle tile
class _VoiceToggleTile extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;
  final IconData icon;
  const _VoiceToggleTile({
    required this.title,
    required this.selected,
    required this.onTap,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),                 // dark box
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.10)), // faint outline
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.white70),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 6),
              _AnimatedSwitch(value: selected, onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedSwitch extends StatelessWidget {
  final bool value;
  final VoidCallback onTap;
  const _AnimatedSwitch({required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: 50,
        height: 28,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? Colors.white : Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24, width: 1),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: value ? Colors.black : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// play / pause 
class _PressablePlayStop extends StatefulWidget {
  final bool isPlaying;
  const _PressablePlayStop({required this.isPlaying});

  @override
  State<_PressablePlayStop> createState() => _PressablePlayStopState();
}

class _PressablePlayStopState extends State<_PressablePlayStop> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    // Base size and pressed “squash” for the play / pause button
    const double base = 120;
    final double width = _pressed ? base + 6 : base;
    final double height = _pressed ? base - 8 : base;

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: _pressed ? 12 : 24,
              offset: Offset(0, _pressed ? 6 : 10),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(
          widget.isPlaying ? Icons.stop : Icons.play_arrow,
          size: 56,
          color: Colors.black,
        ),
      ),
    );
  }
}
