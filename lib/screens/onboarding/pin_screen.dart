import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../../app_state.dart';

/// PIN entry. With [setup] the user creates and confirms a PIN; otherwise
/// it unlocks the app. Frontend mockup — the PIN is not stored or checked.
/// The app PIN. [setup]: choose a new one (typed twice). Otherwise: unlock
/// the app; five wrong tries sign the user out. The root screen moves on
/// by itself once the PIN is set or typed.
class PinScreen extends StatefulWidget {
  const PinScreen({super.key, this.setup = false});
  final bool setup;

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  static const _length = 4;
  String _pin = '';
  String? _first;
  String? _error;

  String get _title {
    if (!widget.setup) return 'ПИН код оруулна уу';
    return _first == null ? 'Шинэ ПИН код' : 'ПИН кодоо давтана уу';
  }

  void _press(String d) {
    if (_pin.length >= _length) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length == _length) {
      Future.delayed(const Duration(milliseconds: 150), _complete);
    }
  }

  Future<void> _complete() async {
    final state = AppScope.read(context);
    if (!widget.setup) {
      if (await state.unlock(_pin)) return;
      if (!mounted) return;
      HapticFeedback.vibrate();
      setState(() {
        _error = 'ПИН код буруу байна';
        _pin = '';
      });
      return;
    }
    if (_first == null) {
      setState(() {
        _first = _pin;
        _pin = '';
      });
    } else if (_first == _pin) {
      await state.setPin(_pin);
    } else {
      HapticFeedback.vibrate();
      setState(() {
        _error = 'ПИН код таарсангүй. Дахин оролдоно уу.';
        _first = null;
        _pin = '';
      });
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            Icon(
              widget.setup ? Icons.lock_outline : Icons.lock,
              color: AppColors.accent,
              size: 40,
            ),
            const SizedBox(height: 16),
            Text(
              _title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _length; i++)
                  AnimatedContainer(
                    duration: kFast,
                    width: 18,
                    height: 18,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length
                          ? AppColors.accent
                          : Colors.transparent,
                      border: Border.all(
                        color: i < _pin.length
                            ? AppColors.accent
                            : AppColors.muted,
                        width: 2,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 20,
              child: Text(
                _error ?? '',
                style: const TextStyle(color: AppColors.red, fontSize: 13),
              ),
            ),
            const Spacer(flex: 2),
            _Keypad(onDigit: _press, onBackspace: _backspace),
            if (!widget.setup)
              TextButton(
                // Forgot it: sign in again with an SMS code, then a new PIN.
                onPressed: () => AppScope.read(context).auth?.signOut(),
                child: const Text('ПИН кодоо мартсан'),
              ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onBackspace});
  final void Function(String) onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.5,
          children: [
            for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
              _Key(label: d, onTap: () => onDigit(d)),
            const SizedBox(),
            _Key(label: '0', onTap: () => onDigit('0')),
            _Key(icon: Icons.backspace_outlined, onTap: onBackspace),
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, required this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 40,
      child: Center(
        child: icon != null
            ? Icon(icon, size: 26)
            : Text(
                label!,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w500,
                ),
              ),
      ),
    );
  }
}
