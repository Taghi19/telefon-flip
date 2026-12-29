import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_lock.dart';
import 'avto/car_store.dart';
import 'bina/bina.dart';
import 'deep_link.dart';
import 'favorites.dart';
import 'market_intel.dart';
import 'push.dart';
import 'recent.dart';
import 'ui.dart';
import 'screens/discovery_screen.dart';
import 'screens/collection_hubs.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Appearance.instance.restore();
  Favorites.instance.load();
  RecentPhones.instance.load();
  CarStore.instance.load();
  HomeStore.instance.load();
  MarketIntel.instance.load();
  DeepLinks.init();
  runApp(const TelefonFlipApp());
  initPush(); // iOS-da heç nə etmir
}

class TelefonFlipApp extends StatelessWidget {
  const TelefonFlipApp({super.key, this.discoveryLoader});
  final DiscoveryLoader? discoveryLoader;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: Appearance.instance,
      builder: (context, mode, _) => MaterialApp(
        title: 'Telefon Flip',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(AppColors.day),
        darkTheme: buildTheme(AppColors.night),
        themeMode: mode,
        themeAnimationDuration: Duration.zero,
        navigatorKey: appNavigatorKey,
        builder: (context, child) {
          final colors = context.palette;
          final overlay = colors.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlay.copyWith(systemNavigationBarColor: colors.bg2,
                systemNavigationBarIconBrightness: colors.dark ? Brightness.light : Brightness.dark),
            child: ColoredBox(color: colors.bg1,
                child: LockGate(child: child ?? const SizedBox())),
          );
        },
        home: HomeShell(discoveryLoader: discoveryLoader),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.discoveryLoader});
  final DiscoveryLoader? discoveryLoader;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  late final List<Widget> _pages = [
    DiscoveryScreen(loader: widget.discoveryLoader, onFollowing: () => setState(() => _tab = 1)),
    const FollowingScreen(),
    const ProfileScreen(),
  ];

  static const _tabs = [
    (Icons.explore_outlined, 'Kəşf et'),
    (Icons.bookmark_border_rounded, 'İzlədiklərim'),
    (Icons.person_outline_rounded, 'Mənim'),
  ];
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: false,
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
        decoration: BoxDecoration(
          color: context.palette.bg2,
          border: Border(top: BorderSide(color: context.palette.border, width: .5)),
        ),
        child: SafeArea(
          top: false,
          child: LayoutBuilder(builder: (context, constraints) {
            const compact = false;
            final minWidth = constraints.maxWidth / _tabs.length;
            final children = [
              for (var i = 0; i < _tabs.length; i++)
                ConstrainedBox(
                  constraints: BoxConstraints(minWidth: minWidth < AppSize.tap ? AppSize.tap : minWidth, minHeight: AppSize.tap),
                  child: _NavItem(
                    icon: _tabs[i].$1, label: _tabs[i].$2,
                    active: i == _tab, compact: compact,
                    onTap: () {
                      if (_tab == i) return;
                      HapticFeedback.selectionClick();
                      setState(() => _tab = i);
                    },
                  ),
                ),
            ];
            if (minWidth < AppSize.tap) {
              return SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: children));
            }
            return Row(children: [for (final item in children) Expanded(child: item)]);
          }),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active,
    required this.onTap, required this.compact});
  final IconData icon;
  final String label;
  final bool active;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? context.palette.green : context.palette.muted;
    return Semantics(
      selected: active, button: true, label: label,
      child: Tooltip(
        message: label, excludeFromSemantics: true,
        child: InkResponse(
          onTap: onTap,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.toggle),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  decoration: BoxDecoration(
                    color: fade(color, active ? .13 : 0),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, size: AppSize.navIcon, color: color),
                ),
                if (!compact)
                  Text(label, style: context.type.caption.copyWith(
                    color: color, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
              ]),
            ),
          ),
        ),
      ),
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
      AnimationController(vsync: this, duration: AppMotion.appear, value: 1);

  @override
  void didUpdateWidget(_FadeOnShow old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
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
