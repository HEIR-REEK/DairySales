import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/repository.dart';
import '../../core/security_service.dart';
import '../../core/widgets.dart';

/// Four-digit PIN pad with a one-time migration for existing six-digit PINs.
class PinScreen extends StatefulWidget {
  const PinScreen.unlock({super.key, required this.onDone, this.farmName = ''})
      : create = false,
        title = 'Welcome back';
  const PinScreen.create(
      {super.key, required this.onDone, this.title = 'Create your PIN'})
      : create = true,
        farmName = '';
  final bool create;
  final String title, farmName;
  final VoidCallback onDone;
  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  final _sec = SecurityService.i;
  String _pin = '';
  String? _first;
  String _msg = '';
  bool _bad = false, _bioReady = false, _busy = false, _creating = false;
  int _entryLength = SecurityService.legacyPinLength;
  int _lock = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _creating = widget.create;
    if (widget.create) {
      _entryLength = SecurityService.pinLength;
    } else {
      _initUnlock();
    }
  }

  Future<void> _initUnlock() async {
    final length = await _sec.savedPinLength;
    final bioEnabled = await _sec.biometricsEnabled;
    final canUseBio = length == SecurityService.pinLength &&
        bioEnabled &&
        await _sec.bio.canUseBiometrics;
    if (!mounted) return;
    setState(() {
      _entryLength = length;
      _bioReady = canUseBio;
    });
    if (canUseBio) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      _bio();
    }
  }

  Future<void> _bio() async {
    if (_busy || _lock > 0) return;
    _busy = true;
    final ok = await _sec.bio.authenticate();
    _busy = false;
    if (ok && mounted) widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startLock(int secs) {
    _timer?.cancel();
    setState(() => _lock = secs);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_lock <= 1) {
        t.cancel();
        setState(() {
          _lock = 0;
          _msg = '';
        });
      } else {
        setState(() => _lock--);
      }
    });
  }

  Future<void> _key(String d) async {
    if (_lock > 0 || _busy || _pin.length >= _entryLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += d;
      _bad = false;
      _msg = '';
    });
    if (_pin.length == _entryLength) await _submit();
  }

  Future<void> _submit() async {
    _busy = true;
    final pin = _pin;
    if (_creating) {
      if (_first == null) {
        setState(() {
          _first = pin;
          _pin = '';
        });
      } else if (_first == pin) {
        await _sec.setPin(pin);
        _busy = false;
        if (mounted) widget.onDone();
        return;
      } else {
        HapticFeedback.heavyImpact();
        setState(() {
          _first = null;
          _pin = '';
          _bad = true;
          _msg = "PINs didn't match. Start again.";
        });
      }
    } else {
      final r = await _sec.verify(pin);
      if (!mounted) return;
      if (r.ok) {
        if (_entryLength > SecurityService.pinLength) {
          setState(() {
            _creating = true;
            _entryLength = SecurityService.pinLength;
            _first = null;
            _pin = '';
            _bad = false;
            _msg = 'Set a new 4-digit PIN to finish updating';
          });
          _busy = false;
          return;
        }
        _busy = false;
        widget.onDone();
        return;
      }
      HapticFeedback.heavyImpact();
      setState(() {
        _pin = '';
        _bad = true;
        _msg = r.lockSeconds > 0
            ? 'Too many attempts'
            : 'Wrong PIN · ${r.attemptsLeft} attempts left';
      });
      if (r.lockSeconds > 0) _startLock(r.lockSeconds);
    }
    _busy = false;
  }

  @override
  Widget build(BuildContext context) {
    final screenTitle =
        _creating && !widget.create ? 'Set a new PIN' : widget.title;
    final sub = _creating
        ? (_first == null
            ? 'Choose a ${SecurityService.pinLength}-digit PIN'
            : 'Confirm your PIN')
        : (widget.farmName.isEmpty
            ? 'Enter your $_entryLength-digit PIN to continue'
            : widget.farmName);
    return Scaffold(
      backgroundColor: C.deep,
      body: Column(children: [
        Expanded(
          flex: 5,
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(gradient: C.heroGradient),
            child: SafeArea(
              bottom: false,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20)),
                      child: Image.asset('assets/images/dairy_mark.png',
                          fit: BoxFit.contain),
                    ),
                    const SizedBox(height: 16),
                    Text(screenTitle,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(sub,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 24),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var k = 0; k < _entryLength; k++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          margin: const EdgeInsets.symmetric(horizontal: 7),
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: k < _pin.length
                                ? (_bad
                                    ? const Color(0xFFFFB4A8)
                                    : Colors.white)
                                : Colors.transparent,
                            border: Border.all(
                                color: _bad
                                    ? const Color(0xFFFFB4A8)
                                    : Colors.white70,
                                width: 1.6),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 20,
                      child: Text(_lock > 0 ? 'Try again in ${_lock}s' : _msg,
                          style: const TextStyle(
                              color: Color(0xFFFFD2CB),
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                  ]),
            ),
          ),
        ),
        Expanded(
          flex: 6,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(28, 18, 28, 8),
            decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
            child: SafeArea(
              top: false,
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final row in const [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9']
                    ])
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final d in row) _Key(d, onTap: () => _key(d))
                          ]),
                    Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _bioReady
                              ? _Key('',
                                  icon: Icons.fingerprint_rounded, onTap: _bio)
                              : const SizedBox(width: 74, height: 56),
                          _Key('0', onTap: () => _key('0')),
                          _Key('',
                              icon: Icons.backspace_outlined,
                              onTap: () => setState(() {
                                    if (_pin.isNotEmpty)
                                      _pin = _pin.substring(0, _pin.length - 1);
                                  })),
                        ]),
                  ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.label, {required this.onTap, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkResponse(
        onTap: onTap,
        radius: 40,
        child: SizedBox(
          width: 74,
          height: 56,
          child: Center(
            child: icon != null
                ? Icon(icon, color: C.green, size: 28)
                : Text(label,
                    style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: C.ink)),
          ),
        ),
      );
}

/// First-run flow: welcome → farm details → PIN → optional biometrics.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  int _step = 0;
  final _farm = TextEditingController(), _owner = TextEditingController();
  final _form = GlobalKey<FormState>();

  Future<void> _pinDone() async {
    await Repo.i.setMeta('farm_name', _farm.text.trim());
    await Repo.i.setMeta('owner_name', _owner.text.trim());
    final sec = SecurityService.i;
    if (await sec.bio.canUseBiometrics && mounted) {
      final on = await confirmDialog(context, 'Enable fingerprint unlock?',
          'Use your fingerprint or face to open DairyTrack faster. Your PIN will always work as a backup.',
          ok: 'Enable');
      if (on && await sec.bio.authenticate()) await sec.setBiometrics(true);
    }
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    if (_step == 2) return PinScreen.create(onDone: _pinDone);
    if (_step == 1) {
      return Scaffold(
        appBar: AppBar(
            leading: BackButton(onPressed: () => setState(() => _step = 0))),
        body: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const Text('Tell us about your farm',
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
            const SizedBox(height: 6),
            const Text('This appears on your dashboard and reports.',
                style: subStyle),
            const SizedBox(height: 26),
            TextFormField(
                controller: _farm,
                textCapitalization: TextCapitalization.words,
                decoration: dec('Farm name', icon: Icons.home_work_outlined),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Enter a farm name' : null),
            const SizedBox(height: 14),
            TextFormField(
                controller: _owner,
                textCapitalization: TextCapitalization.words,
                decoration:
                    dec('Your name', icon: Icons.person_outline_rounded),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Enter your name' : null),
            const SizedBox(height: 28),
            FilledButton(
                onPressed: () {
                  if (_form.currentState!.validate()) setState(() => _step = 2);
                },
                child: const Text('Continue')),
          ]),
        ),
      );
    }
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: C.heroGradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Spacer(),
              Image.asset(
                'assets/images/dairy_logo.png',
                width: 290,
                height: 100,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
              ),
              const SizedBox(height: 18),
              const Text('Your whole dairy farm, in your pocket.',
                  style: TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 34),
              for (final f in const [
                [
                  Icons.water_drop_rounded,
                  'Record milk from every cow, every session'
                ],
                [
                  Icons.storefront_rounded,
                  'Customer prices, sales and who owes you'
                ],
                [
                  Icons.insights_rounded,
                  'Expenses, profit and monthly reports'
                ],
                [
                  Icons.lock_rounded,
                  'Works offline. Your data stays on this phone'
                ],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(children: [
                    Icon(f[0] as IconData,
                        color: const Color(0xFFB8F0CB), size: 22),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Text(f[1] as String,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600))),
                  ]),
                ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white, foregroundColor: C.deep),
                onPressed: () => setState(() => _step = 1),
                child: const Text('Get started'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
