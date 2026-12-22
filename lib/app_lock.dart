/// Face ID / Touch ID / kod ilə tətbiq kilidi.
///
/// Açıq olanda: tətbiq açılanda və 30 saniyədən çox arxa fonda qalıb
/// qayıdanda kimlik yoxlanır. Ayar telefonda saxlanılır.
library;

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui.dart';
import 'deep_link.dart';

class AppLock {
  static const _key = 'app_lock_v1';
  static final _auth = LocalAuthentication();

  /// Arxa fonda bu qədərdən çox qalanda yenidən kilidlənir.
  static const relockAfter = Duration(seconds: 30);

  static Future<bool> enabled() async => (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  static Future<void> setEnabled(bool v) async => (await SharedPreferences.getInstance()).setBool(_key, v);

  /// Telefonda biometrik və ya kod kilidi qurulubmu
  static Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// "Face ID", "Touch ID" və ya "kod"
  static Future<String> methodName() async {
    try {
      final t = await _auth.getAvailableBiometrics();
      if (t.contains(BiometricType.face)) return 'Face ID';
      if (t.contains(BiometricType.fingerprint)) return 'Touch ID';
    } catch (_) {}
    return 'kod';
  }

  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(localizedReason: reason);
    } catch (_) {
      return false;
    }
  }
}

/// Bütün tətbiqi bürüyür; kilid açıq olanda məzmunu örtür.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool? _locked; // null = hələ yoxlanmayıb
  bool _authing = false;
  final Set<ModalRoute<dynamic>> _guardedRoutes = {};
  final _backGuard = _LockPopEntry();

  void _guardRoutes() {
    if (!mounted) return;
    void visit(Element element) {
      final route = element is StatefulElement ? ModalRoute.of(element) : null;
      if (route != null && _guardedRoutes.add(route)) {
        route.registerPopEntry(_backGuard);
      }
      element.visitChildren(visit);
    }
    (context as Element).visitChildren(visit);
    _backGuard.canPopNotifier.value = _locked == false;
  }
  DateTime? _pausedAt;
  String _method = 'Face ID';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeepLinks.setGateLocked(true);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final route in _guardedRoutes) {
      route.unregisterPopEntry(_backGuard);
    }
    super.dispose();
  }

  Future<void> _init() async {
    final on = await AppLock.enabled();
    if (on) _method = await AppLock.methodName();
    if (!mounted) return;
    setState(() => _locked = on);
    DeepLinks.setGateLocked(on);
    if (on) _unlock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      DeepLinks.setGateLocked(true);
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final away = _pausedAt;
      _pausedAt = null;
      if (away != null && DateTime.now().difference(away) > AppLock.relockAfter && _locked == false) {
        DeepLinks.setGateLocked(true);
        AppLock.enabled().then((on) {
          if (on && mounted) {
            setState(() => _locked = true);
            _unlock();
          }
          if (!on && mounted) DeepLinks.setGateLocked(false);
        });
      } else if (_locked == false) {
        DeepLinks.setGateLocked(false);
      }
    }
  }

  @override
  Future<bool> didPopRoute() async => _locked != false;

  Future<void> _unlock() async {
    if (_authing) return;
    setState(() => _authing = true);
    final ok = await AppLock.authenticate('Telefon Flip-i açmaq üçün');
    if (!mounted) return;
    setState(() {
      _authing = false;
      if (ok) _locked = false;
    });
    if (ok) DeepLinks.setGateLocked(false);
  }

  @override
  Widget build(BuildContext context) {
    final locked = _locked;

    WidgetsBinding.instance.addPostFrameCallback((_) => _guardRoutes());
    return Stack(fit: StackFit.expand, children: [
      ExcludeSemantics(
        excluding: locked != false,
        child: ExcludeFocus(excluding: locked != false, child: widget.child),
      ),
      if (locked != false)
        Positioned.fill(
          child: Listener(
           behavior: HitTestBehavior.opaque,
           child: Material(
            color: context.palette.bg1,
            child: locked == null
                ? const SizedBox.shrink()
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpace.xl),
                      child: Column(children: [
                        const Spacer(flex: 3),
                        const BrandMark(size: AppSize.lock),
                        const SizedBox(height: AppSpace.lg),
                        Text('Telefon Flip', style: context.type.title),
                        const SizedBox(height: AppSpace.compact),
                        Text('Tətbiq kilidlidir', style: context.type.footnote),
                        const Spacer(flex: 4),
                        GradientButton(
                          label: '$_method ilə aç',
                          icon: _method == 'Face ID' ? Icons.face_rounded : Icons.lock_open_rounded,
                          loading: _authing,
                          onTap: _unlock,
                        ),
                        const SizedBox(height: AppSpace.lg),
                      ]),
                    ),
                  ),
           ),
          ),
        ),
    ]);
  }
}

class _LockPopEntry implements PopEntry<Object?> {
  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(false);
  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {}
  @override
  void onPopInvoked(bool didPop) {}
}
