import 'package:audioplayers/audioplayers.dart';
import 'package:drum_trainer/pages/library.dart';
import 'package:drum_trainer/pages/metronome.dart';
import 'package:drum_trainer/pages/profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import '../core/stats_service.dart';

// setup on start, and bottom app navigation buttons

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StatsService.instance.init(); // load saved stats from SharedPreferences

  // Prefer highest available refresh rate on android
  try {
    await FlutterDisplayMode.setHighRefreshRate();
  } catch (_) {
    // ignore if not supported
  }

  // Route all app audio (including SFX) through the media stream on android
  // to allow volume buttons to work
  AudioPlayer.global.setAudioContext(
    const AudioContext(
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: [AVAudioSessionOptions.mixWithOthers],
      ),
      android: AudioContextAndroid(
        usageType: AndroidUsageType.media, // media stream -> volume buttons apply
        audioFocus: AndroidAudioFocus.gainTransientMayDuck,
      ),
    ),
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'drum trainer',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black, // prevent gray flash
        primaryColor: Colors.white,
        bottomNavigationBarTheme: BottomNavigationBarThemeData(
          backgroundColor: Colors.transparent,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.grey.shade500,
        ),
      ),
      home: const MainPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    LibraryPage(),
    MetronomePage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final double fadeHeight = bottomInset + 40; // even shorter fade

    return Scaffold(
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: _pages[_currentIndex],
          ),
          // Fade behind nav
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                height: fadeHeight,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black,
                      Color.fromRGBO(0, 0, 0, 0.6),
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.25, 1.0], // concentrate fade near bottom
                  ),
                ),
              ),
            ),
          ),
          // Invisible safe area: blocks taps to page content around the nav
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {}, // absorb taps
              child: const SizedBox(height: 20),
            ),
          ),
        ],
      ),
      bottomNavigationBar: AnimatedNavBar(
        index: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
      ),
    );
  }
}

class AnimatedNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const AnimatedNavBar({super.key, required this.index, required this.onTap});

  static const _items = <_NavItem>[
    _NavItem(Icons.menu_book, 'Library'),
    _NavItem(Icons.access_time, 'Metronome'),
    _NavItem(Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    const double barBaseHeight = 64.0;
    final double barTotalHeight = barBaseHeight + bottomInset;

    return Container(
      height: barTotalHeight,
      decoration: const BoxDecoration(
        color: Colors.black, // solid black behind the nav
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final count = _items.length;
            const hPad = 16.0;
            final itemWidth = (width - hPad * 2) / count;

            return Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: hPad),
                  child: Row(
                    children: List.generate(count, (i) {
                      final selected = i == index;
                      final Color itemColor = selected ? Colors.white : Colors.white.withOpacity(0.35);

                      return SizedBox(
                        width: itemWidth,
                        height: barBaseHeight,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => onTap(i),
                          child: Center(
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutBack,
                              scale: selected ? 1.08 : 1.0, // icon + label grow together
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (_items[i].label == 'Metronome')
                                    ImageIcon(
                                      const AssetImage('assets/metronome_icon.png'),
                                      size: 24,
                                      color: itemColor,
                                    )
                                  else
                                    Icon(
                                      _items[i].icon,
                                      color: itemColor,
                                      size: 24,
                                    ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _items[i].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: itemColor,
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                      fontSize: selected ? 12 : 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                  }),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem(this.icon, this.label);
}
