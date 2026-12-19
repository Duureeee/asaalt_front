import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../app_state.dart';
import '../../auth/auth_service.dart';
import '../../theme.dart';

/// Step 2: enter the 6-digit SMS code. With Firebase set up the code is
/// checked for real; without it (no [AppState.auth]) any code is accepted.
class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.phone});
  final String phone;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  static const _length = 6;
  int _resendIn = 30;
  Timer? _timer;
  late final AuthService? _auth = AppScope.read(context).auth;
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tick();
    _auth?.addListener(_onAuthChanged);
  }

  /// Android can read the SMS by itself and sign in with nothing typed.
  void _onAuthChanged() {
    if (_auth!.signedIn) _goNext();
  }

  void _tick() {
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _auth?.removeListener(_onAuthChanged);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _goNext() {
    if (_done || !mounted) return;
    _done = true;
    // The root screen takes it from here: profile, PIN, car.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RootScreen()),
      (_) => false,
    );
  }

  Future<void> _submit(String code) async {
    if (code.length != _length || _busy) return;
    final auth = _auth;
    if (auth != null) {
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await auth.confirmCode(code);
      } on AuthFailure catch (e) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = e.message;
          _controller.clear();
        });
        _focus.requestFocus();
        return;
      }
    }
    _goNext();
  }

  Future<void> _resend() async {
    setState(() {
      _resendIn = 30;
      _error = null;
    });
    _tick();
    try {
      await _auth?.sendCode('+976${widget.phone}');
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _controller.text;
    return Scaffold(
      appBar: AppBar(),
      body: GestureDetector(
        onTap: () => _focus.requestFocus(),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Баталгаажуулах код',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                '+976 ${widget.phone} дугаарт илгээсэн 6 оронтой кодыг оруулна уу.',
                style: const TextStyle(color: AppColors.muted, fontSize: 15),
              ),
              const SizedBox(height: 32),
              Stack(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < _length; i++)
                        _Digit(
                          value: i < code.length ? code[i] : '',
                          active: i == code.length,
                        ),
                    ],
                  ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        controller: _controller,
                        focusNode: _focus,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(_length),
                        ],
                        onChanged: (v) {
                          setState(() {
                            if (v.isNotEmpty) _error = null;
                          });
                          _submit(v);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.red, fontSize: 13),
                  ),
                ),
              const SizedBox(height: 24),
              Center(
                child: _resendIn > 0
                    ? Text(
                        'Дахин илгээх ($_resendIn)',
                        style: const TextStyle(color: AppColors.muted),
                      )
                    : TextButton(
                        onPressed: _resend,
                        child: const Text('Кодыг дахин илгээх'),
                      ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  onPressed: code.length == _length && !_busy
                      ? () => _submit(code)
                      : null,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Баталгаажуулах'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Digit extends StatelessWidget {
  const _Digit({required this.value, required this.active});
  final String value;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: kFast,
      width: 48,
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? AppColors.accent : AppColors.divider,
          width: active ? 2 : 1,
        ),
      ),
      child: Text(
        value,
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
      ),
    );
  }
}
