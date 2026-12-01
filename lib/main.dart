import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'favorites.dart';
import 'screens/saved_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  Favorites.instance.load();
  runApp(const TelefonFlipApp());
}

class TelefonFlipApp extends StatelessWidget {
  const TelefonFlipApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Telefon Flip',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      darkTheme: buildTheme(),
      themeMode: ThemeMode.dark,
      builder: (context, child) => AuroraBackground(child: child ?? const SizedBox()),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  static const _pages = [SearchScreen(), SavedScreen(), SettingsScreen()];

  static const _tabs = [
    (Icons.search_rounded, 'Axtarış'),
    (Icons.favorite_rounded, 'Saxlanılan'),
    (Icons.tune_rounded, 'Ayarlar'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          for (var i = 0; i < 3; i++)
            Positioned.fill(
              child: IgnorePointer(
                ignoring: i != _tab,
                child: TickerMode(
                  enabled: i == _tab,
                  child: AnimatedOpacity(
                    opacity: i == _tab ? 1 : 0,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOut,
                    child: AnimatedSlide(
                      offset: i == _tab ? Offset.zero : const Offset(0, .02),
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutCubic,
                      child: _pages[i],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        child: Glass(
          blur: true,
          radius: 30,
          padding: const EdgeInsets.all(6),
          child: LayoutBuilder(builder: (context, c) {
            final w = c.maxWidth / _tabs.length;
            return SizedBox(
              height: 58,
              child: Stack(children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutBack,
                  left: w * _tab,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: AppColors.accent,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: fade(AppColors.violet, .55), blurRadius: 18)],
                    ),
                  ),
                ),
                Row(children: [
                  for (var i = 0; i < _tabs.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == _tab) return;
                          HapticFeedback.selectionClick();
                          setState(() => _tab = i);
                        },
                        child: _NavItem(
                          icon: _tabs[i].$1,
                          label: _tabs[i].$2,
                          active: i == _tab,
                          badge: i == 1,
                        ),
                      ),
                    ),
                ]),
              ]),
            );
          }),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active, this.badge = false});
  final IconData icon;
  final String label;
  final bool active;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final iconW = AnimatedScale(
      scale: active ? 1.12 : 1,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutBack,
      child: Icon(icon, color: active ? Colors.white : AppColors.muted),
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (badge)
          ListenableBuilder(
            listenable: Favorites.instance,
            builder: (context, _) {
              final n = Favorites.instance.count;
              return Badge(
                isLabelVisible: n > 0,
                backgroundColor: AppColors.pink,
                label: Text('$n'),
                child: iconW,
              );
            },
          )
        else
          iconW,
        const SizedBox(height: 2),
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 250),
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? Colors.white : AppColors.muted,
          ),
          child: Text(label),
        ),
      ],
    );
  }
}
