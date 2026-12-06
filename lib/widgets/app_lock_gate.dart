import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../services/app_preferences.dart';
import 'shared.dart';

class AppLockGate extends StatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  final LocalAuthentication _auth = LocalAuthentication();
  bool _ready = false;
  bool _enabled = false;
  bool _locked = true;
  bool _authenticating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  Future<void> _initialize() async {
    _enabled = await AppPreferences.biometricLockEnabled;
    if (!_enabled) {
      if (mounted) {
        setState(() {
          _ready = true;
          _locked = false;
        });
      }
      return;
    }
    if (mounted) setState(() => _ready = true);
    await _authenticate();
  }

  Future<void> _authenticate() async {
    if (!_enabled || _authenticating || !mounted) return;
    setState(() {
      _authenticating = true;
      _error = null;
      _locked = true;
    });
    try {
      final accepted = await _auth.authenticate(
        localizedReason: 'تحقق من هويتك لفتح تطبيق إدارة المتجر',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      if (mounted) {
        setState(() {
          _locked = !accepted;
          _error = accepted ? null : 'لم يتم التحقق. حاول مرة أخرى.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _locked = true;
          _error = 'تعذر تشغيل التحقق. أعد المحاولة أو تحقق من قفل الجهاز.';
        });
      }
    } finally {
      if (mounted) setState(() => _authenticating = false);
    }
  }

  Future<void> _syncLockPreference(AppLifecycleState lifecycleState) async {
    final enabled = await AppPreferences.biometricLockEnabled;
    if (!mounted) return;
    if (!enabled) {
      setState(() {
        _enabled = false;
        _locked = false;
        _error = null;
      });
      return;
    }

    setState(() {
      _enabled = true;
      if (lifecycleState != AppLifecycleState.resumed && !_authenticating) {
        _locked = true;
      }
    });
    if (lifecycleState == AppLifecycleState.resumed && !_authenticating) {
      await _authenticate();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_ready ||
        (state != AppLifecycleState.inactive &&
            state != AppLifecycleState.paused &&
            state != AppLifecycleState.hidden &&
            state != AppLifecycleState.resumed)) {
      return;
    }
    _syncLockPreference(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || (_enabled && _locked)) {
      return Scaffold(
        backgroundColor: canvas,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fingerprint, size: 64, color: ink),
                  const SizedBox(height: 16),
                  const Text('التطبيق مقفل',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: ink)),
                  const SizedBox(height: 8),
                  Text(_error ?? 'استخدم البصمة أو قفل شاشة الجهاز للمتابعة.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _authenticating ? null : _authenticate,
                    icon: _authenticating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.lock_open),
                    label:
                        Text(_authenticating ? 'جارٍ التحقق…' : 'فتح التطبيق'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return widget.child;
  }
}
