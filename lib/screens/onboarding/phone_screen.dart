import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../app_state.dart';
import '../../auth/auth_service.dart';
import '../../theme.dart';
import 'otp_screen.dart';

/// Step 1: enter phone number. With Firebase set up this texts a real code;
/// without it (no [AppState.auth]) it is a mockup and no SMS is sent.
class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;
  bool get _valid => _phone.text.replaceAll(RegExp(r'\D'), '').length == 8;

  Future<void> _continue() async {
    final auth = AppScope.read(context).auth;
    final number = _phone.text;
    if (auth != null) {
      setState(() {
        _busy = true;
        _error = null;
      });
      try {
        await auth.sendCode('+976$number');
      } on AuthFailure catch (e) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = e.message;
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _busy = false);
    }
    // Android may have read the SMS and signed in already: skip the code.
    final signedIn = auth?.signedIn ?? false;
    if (signedIn) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const RootScreen()),
        (_) => false,
      );
      return;
    }
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => OtpScreen(phone: number)));
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Утасны дугаар',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Баталгаажуулах код илгээнэ. Энэ дугаараар нэвтэрнэ.',
              style: TextStyle(color: AppColors.muted, fontSize: 15),
            ),
            const SizedBox(height: 28),
            Container(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Text(
                    '🇲🇳  +976',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 12),
                  Container(width: 1, height: 28, color: AppColors.divider),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _phone,
                      autofocus: true,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) => setState(() => _error = null),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(8),
                      ],
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.5,
                      ),
                      decoration: const InputDecoration(
                        hintText: '99112233',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 18),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.red, fontSize: 13),
                ),
              ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                onPressed: _valid && !_busy ? _continue : null,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Үргэлжлүүлэх'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Үргэлжлүүлснээр та үйлчилгээний нөхцөлийг зөвшөөрнө.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
