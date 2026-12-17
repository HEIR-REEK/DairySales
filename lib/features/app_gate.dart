import 'package:flutter/material.dart';

import '../core/repository.dart';
import '../core/security_service.dart';
import '../core/widgets.dart';
import 'auth/auth.dart';
import 'shell.dart';

enum _Stage { loading, welcome, locked, open }

/// Decides between onboarding, PIN lock and the app. Re-locks after the app has
/// been in the background for a short while.
class AppGate extends StatefulWidget {
  const AppGate({super.key});
  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> with WidgetsBindingObserver {
  _Stage _stage = _Stage.loading;
  String _farm = '';
  DateTime? _pausedAt;
  static const _relockAfter = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _init() async {
    final has = await SecurityService.i.hasPin;
    _farm = await Repo.i.meta('farm_name') ?? '';
    if (mounted) setState(() => _stage = has ? _Stage.locked : _Stage.welcome);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) _pausedAt = DateTime.now();
    if (s == AppLifecycleState.resumed && _stage == _Stage.open && _pausedAt != null) {
      if (DateTime.now().difference(_pausedAt!) > _relockAfter) setState(() => _stage = _Stage.locked);
      _pausedAt = null;
    }
  }

  Future<void> _open() async {
    _farm = await Repo.i.meta('farm_name') ?? '';
    if (mounted) setState(() => _stage = _Stage.open);
  }

  @override
  Widget build(BuildContext context) => switch (_stage) {
        _Stage.loading => const Scaffold(
            backgroundColor: C.deep, body: Center(child: CircularProgressIndicator(color: Colors.white))),
        _Stage.welcome => OnboardingFlow(onDone: _open),
        _Stage.locked => PinScreen.unlock(farmName: _farm, onDone: _open),
        _Stage.open => AppShell(onLock: () => setState(() => _stage = _Stage.locked)),
      };
}
