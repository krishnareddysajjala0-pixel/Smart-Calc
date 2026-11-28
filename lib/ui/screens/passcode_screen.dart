import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../../state/app_controller.dart';

class PasscodeScreen extends StatefulWidget {
  final AppController controller;
  final bool isSetupMode;
  final VoidCallback? onUnlocked;

  const PasscodeScreen({
    super.key,
    required this.controller,
    this.isSetupMode = false,
    this.onUnlocked,
  });

  @override
  State<PasscodeScreen> createState() => _PasscodeScreenState();
}

class _PasscodeScreenState extends State<PasscodeScreen> {
  String _pin = '';
  String? _firstPin; // used during setup confirmation
  String _error = '';
  final LocalAuthentication _auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    if (!widget.isSetupMode && widget.controller.settings.biometricEnabled) {
      Future.microtask(_tryBiometric);
    }
  }

  Future<void> _tryBiometric() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) return;
      final ok = await _auth.authenticate(
        localizedReason: 'Unlock Smart Calc',
      );
      if (ok && mounted) {
        widget.controller.unlockApp();
        widget.onUnlocked?.call();
      }
    } catch (_) {}
  }

  void _tapDigit(String d) {
    if (_pin.length >= 4) return;
    setState(() {
      _error = '';
      _pin += d;
    });
    if (_pin.length == 4) {
      _handleComplete();
    }
  }

  void _backspace() {
    if (_pin.isNotEmpty) {
      setState(() => _pin = _pin.substring(0, _pin.length - 1));
    }
  }

  Future<void> _handleComplete() async {
    if (widget.isSetupMode) {
      if (_firstPin == null) {
        setState(() {
          _firstPin = _pin;
          _pin = '';
        });
      } else if (_firstPin == _pin) {
        await widget.controller.updateSettings(
          widget.controller.settings.copyWith(
            passcodeEnabled: true,
            passcode: _pin,
          ),
        );
        if (mounted) Navigator.of(context).pop(true);
      } else {
        setState(() {
          _firstPin = null;
          _pin = '';
          _error = 'Passcodes did not match. Try again.';
        });
      }
    } else {
      if (_pin == widget.controller.settings.passcode) {
        widget.controller.unlockApp();
        widget.onUnlocked?.call();
      } else {
        setState(() {
          _pin = '';
          _error = 'Incorrect passcode';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.controller.settings.activeTheme(
        MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    final prompt = widget.isSetupMode
        ? (_firstPin == null ? 'Enter New 4-Digit Passcode' : 'Confirm Passcode')
        : 'Enter Passcode to Unlock Smart Calc';

    Widget keyBtn(String text, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(36),
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: widget.isSetupMode
          ? AppBar(
              backgroundColor: Color(theme.actionBarBg),
              foregroundColor: Color(theme.actionBarText),
              title: const Text('Passcode Security'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline,
                  size: 46, color: Color(theme.actionBarBg)),
              const SizedBox(height: 14),
              Text(prompt,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w500)),
              const SizedBox(height: 20),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  4,
                  (i) => Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length
                          ? Color(theme.actionBarBg)
                          : Colors.transparent,
                      border: Border.all(
                          color: Color(theme.actionBarBg), width: 2),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(_error, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 24),
              for (final row in [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      keyBtn(row[0], () => _tapDigit(row[0])),
                      const SizedBox(width: 20),
                      keyBtn(row[1], () => _tapDigit(row[1])),
                      const SizedBox(width: 20),
                      keyBtn(row[2], () => _tapDigit(row[2])),
                    ],
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 72,
                    height: 72,
                    child: (!widget.isSetupMode &&
                            widget.controller.settings.biometricEnabled)
                        ? IconButton(
                            icon: const Icon(Icons.fingerprint, size: 32),
                            onPressed: _tryBiometric,
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 20),
                  keyBtn('0', () => _tapDigit('0')),
                  const SizedBox(width: 20),
                  InkWell(
                    onTap: _backspace,
                    borderRadius: BorderRadius.circular(36),
                    child: const SizedBox(
                      width: 72,
                      height: 72,
                      child: Icon(Icons.backspace_outlined, size: 26),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
