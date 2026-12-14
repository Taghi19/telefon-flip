import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_lock.dart';
import 'avto/car_store.dart';
import 'bina/bina.dart';
import 'deep_link.dart';
import 'favorites.dart';
import 'market_intel.dart';
import 'recent.dart';
import 'screens/avto_screen.dart';
import 'screens/bid_screen.dart';
import 'screens/bina_screen.dart';
import 'screens/journal_screen.dart';
import 'screens/product_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light.copyWith(
    systemNavigationBarColor: AppColors.bg2,
  ));
  Favorites.instance.load();
  RecentPhones.instance.load();
  CarStore.instance.load();
  HomeStore.instance.load();
  MarketIntel.instance.load();
  DeepLinks.init();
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
      navigatorKey: appNavigatorKey,
      // Kilid Navigator-un üstündədir: açıq olan bütün səhifələri (linkdən açılanlar da) örtür
      builder: (context, child) => AuroraBackground(child: LockGate(child: child ?? const SizedBox())),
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
    ProductScreen(),
    AvtoScreen(),
    BinaScreen(),
    BidScreen(),
    JournalScreen(),
    SettingsScreen(),
  ];

  static const _tabs = [
    (Icons.phone_iphone_rounded, 'Telefon'),
    (Icons.search_rounded, 'Axtar'),
    (Icons.directions_car_outlined, 'Avto'),
    (Icons.apartment_rounded, 'Bina'),
    (Icons.gavel_rounded, 'Bid'),
    (Icons.receipt_long_outlined, 'Jurnal'),
    (Icons.settings_outlined, 'Ayarlar'),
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
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.bg2,
          border: Border(top: BorderSide(color: AppColors.border, width: .5)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 52,
            child: Row(children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == _tab,
                    label: _tabs[i].$2,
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
                      ),
                    ),
                  ),
                ),
            ]),
          ),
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
    final c = active ? AppColors.green : AppColors.muted;
    final iconW = Icon(icon, size: 23, color: c);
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
                backgroundColor: AppColors.green,
                textColor: AppColors.onGreen,
                label: Text('$n'),
                child: iconW,
              );
            },
          )
        else
          iconW,
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(fontSize: 10, fontWeight: active ? FontWeight.w600 : FontWeight.w500, color: c),
          ),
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
      AnimationController(vsync: this, duration: const Duration(milliseconds: 180), value: 1);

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
            child: Transform.translate(offset: Offset(0, (1 - v) * 4), child: child),
          );
        },
      );
}
