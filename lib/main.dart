import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'core/core.dart';
import 'screens/quran_tab.dart';
import 'screens/read_tab.dart';
import 'screens/settings_tab.dart';
import 'screens/tawasul.dart';

Future<void> _init() async {
  await settings.load();
  await tawasul.load();
  await QuranData.load();
  await Tafsir.I.load();
  WidgetSync.start();
  Future.delayed(const Duration(seconds: 6), () => Updater.I.check(silent: true));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.rifqi.alquran_tawasul.audio',
      androidNotificationChannelName: 'Pemutar suara',
      androidNotificationOngoing: true,
    );
  } catch (_) {}
  BgService.init();
  WidgetsBinding.instance.addPostFrameCallback((_) => BgService.askNotificationPermission());
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (c, _) {
          final dark = settings.pal.dark;
          return MaterialApp(
            title: 'Al Quran dan Tawasul',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: messengerKey,
            theme: ThemeData(
              useMaterial3: true,
              brightness: dark ? Brightness.dark : Brightness.light,
              colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFF12A36B), brightness: dark ? Brightness.dark : Brightness.light),
              scaffoldBackgroundColor: Colors.transparent,
              splashFactory: InkRipple.splashFactory,
            ),
            home: const Boot(),
          );
        },
      );
}

class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  late final Future<void> _f = _init();
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _f,
        builder: (c, s) {
          Widget child;
          if (s.connectionState != ConnectionState.done) {
            child = const Scaffold(
                backgroundColor: Color(0xFF11141F), body: Center(child: CircularProgressIndicator(color: Color(0xFF3DDC97))));
          } else if (s.hasError) {
            child = Scaffold(
                backgroundColor: const Color(0xFF11141F),
                body: Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Gagal memuat data Al-Quran.\n${s.error}', style: const TextStyle(color: Colors.white)),
                )));
          } else {
            child = const Shell();
          }
          return AnimatedSwitcher(duration: const Duration(milliseconds: 500), child: child);
        },
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive(this.child);
  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _ShellState extends State<Shell> {
  final _pc = PageController();
  int _i = 0;

  static const _items = [
    (Icons.auto_stories_rounded, 'Quran'),
    (Icons.headphones_rounded, 'Mendengarkan'),
    (Icons.folder_special_rounded, 'Tawasul'),
    (Icons.settings_rounded, 'Pengaturan'),
  ];

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  Future<void> _go(int i) async {
    if (i == _i) return;
    // lompat ke tetangga dulu agar halaman di antaranya tidak ikut dibangun (lebih mulus)
    motion.value = true;
    if ((i - _i).abs() > 1) _pc.jumpToPage(i > _i ? i - 1 : i + 1);
    await _pc.animateToPage(i, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    motion.value = false;
  }

  @override
  Widget build(BuildContext context) => sb((c, p) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: AppBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            extendBody: true,
            body: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.depth != 0) return false;
                if (n is ScrollStartNotification || n is ScrollUpdateNotification) {
                  motion.value = true;
                } else if (n is ScrollEndNotification) {
                  motion.value = false;
                }
                return false;
              },
              child: PageView(
              controller: _pc,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (i) => setState(() => _i = i),
              children: [
                _KeepAlive(const QuranTab()),
                _KeepAlive(const ReadTab()),
                _KeepAlive(const TawasulTab()),
                _KeepAlive(const SettingsTab()),
              ],
            ),
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(34),
                  child: ValueListenableBuilder<bool>(
                    valueListenable: motion,
                    builder: (_, moving, ch) => moving ? ch! : BackdropFilter(filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28), child: ch),
                    child: Container(
                      height: 70,
                      decoration: BoxDecoration(
                        color: p.glass,
                        borderRadius: BorderRadius.circular(34),
                        border: Border.all(color: p.glassBorder),
                      ),
                      child: Row(children: [
                        for (int i = 0; i < _items.length; i++)
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _go(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 380),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: _i == i ? p.accent.withValues(alpha: 0.20) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(28),
                                ),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  AnimatedScale(
                                    scale: _i == i ? 1.18 : 1,
                                    duration: const Duration(milliseconds: 380),
                                    curve: Curves.easeOutBack,
                                    child: Icon(_items[i].$1, size: 24, color: _i == i ? p.accent : p.sub),
                                  ),
                                  const SizedBox(height: 2),
                                  AnimatedDefaultTextStyle(
                                    duration: const Duration(milliseconds: 300),
                                    style: uiStyle(10.5, _i == i ? p.accent : p.sub, w: _i == i ? FontWeight.w700 : FontWeight.w500),
                                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(_items[i].$2, maxLines: 1)),
                                  ),
                                ]),
                              ),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
}
