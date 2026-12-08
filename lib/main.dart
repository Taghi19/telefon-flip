import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'avto/car_store.dart';
import 'bina/bina.dart';
import 'favorites.dart';
import 'market_intel.dart';
import 'recent.dart';
import 'screens/avto_screen.dart';
import 'screens/bid_screen.dart';
import 'screens/bina_screen.dart';
import 'screens/journal_screen.dart';
import 'screens/saved_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  Favorites.instance.load();
  RecentPhones.instance.load();
  CarStore.instance.load();
  HomeStore.instance.load();
  MarketIntel.instance.load();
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

  static const _pages = [
    SearchScreen(),
    AvtoScreen(),
    BinaScreen(),
    BidScreen(),
    SavedScreen(),
    JournalScreen(),
    SettingsScreen(),
  ];

  static const _tabs = [
    (Icons.search_rounded, 'Telefon'),
    (Icons.directions_car_rounded, 'Avto'),
    (Icons.home_work_rounded, 'Bina'),
    (Icons.gavel_rounded, 'Bid'),
    (Icons.favorite_rounded, 'Saxlanılan'),
    (Icons.receipt_long_rounded, 'Jurnal'),
    (Icons.tune_rounded, 'Ayarlar'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _tab,
        children: [
          for (var i = 0; i < _pages.length; i++)
            TickerMode(
              enabled: i == _tab,
              child: _FadeOnShow(active: i == _tab, child: _pages[i]),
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
                          badge: i == 4,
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
            fontSize: 10.5,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? Colors.white : AppColors.muted,
          ),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1)),
        ),
      ],
    );
  }
}

/// Tab görünəndə yumşaq görünmə animasiyası (state itmir).
class _FadeOnShow extends StatefulWidget {
  const _FadeOnShow({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_FadeOnShow> createState() => _FadeOnShowState();
}

class _FadeOnShowState extends State<_FadeOnShow> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);

  @override
  void didUpdateWidget(_FadeOnShow old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final v = Curves.easeOutCubic.transform(_c.value);
          return Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child),
          );
        },
      );
}
