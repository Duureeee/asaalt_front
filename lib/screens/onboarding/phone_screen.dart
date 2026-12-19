import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../main.dart';
import '../../app_state.dart';
import '../../auth/auth_service.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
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
  final _focus = FocusNode();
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
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const StepHeader(step: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                children: [
                  Text('Утасны дугаараа\nоруулна уу', style: AppText.h1),
                  const SizedBox(height: 8),
                  const Text(
                    'Баталгаажуулах 6 оронтой код SMS-ээр илгээнэ.',
                    style: TextStyle(color: AppColors.muted, fontSize: 14),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: const Row(
                          children: [
                            MongolianFlag(),
                            SizedBox(width: 8),
                            Text(
                              '+976',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ListenableBuilder(
                          listenable: _focus,
                          builder: (context, _) => AnimatedContainer(
                            duration: kFast,
                            height: 56,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.centerLeft,
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _focus.hasFocus
                                    ? AppColors.accent
                                    : AppColors.stroke,
                                width: _focus.hasFocus ? 1.5 : 1,
                              ),
                            ),
                            child: TextField(
                              controller: _phone,
                              focusNode: _focus,
                              autofocus: true,
                              keyboardType: TextInputType.phone,
                              cursorColor: AppColors.accent,
                              onChanged: (_) => setState(() => _error = null),
                              onSubmitted: (_) {
                                if (_valid && !_busy) _continue();
                              },
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(8),
                              ],
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                              decoration: const InputDecoration(
                                hintText: '9911 2233',
                                hintStyle: TextStyle(color: AppColors.muted),
                                border: InputBorder.none,
                                isCollapsed: true,
                              ),
                            ),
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
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  const Text.rich(
                    TextSpan(
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                      children: [
                        TextSpan(text: 'Үргэлжлүүлснээр та '),
                        TextSpan(
                          text: 'үйлчилгээний нөхцөл',
                          style: TextStyle(color: AppColors.accent),
                        ),
                        TextSpan(text: '-ийг зөвшөөрнө.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  GradientButton(
                    label: 'Код авах',
                    busy: _busy,
                    onPressed: _valid && !_busy ? _continue : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Back button and the three-step progress dashes of sign-in.
class StepHeader extends StatelessWidget {
  const StepHeader({super.key, required this.step, this.steps = 3});
  final int step;
  final int steps;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 0),
      child: Row(
        children: [
          if (canPop)
            CircleIconButton(
              icon: LucideIcons.chevronLeft,
              size: 38,
              tooltip: 'Буцах',
              onTap: () => Navigator.of(context).maybePop(),
            )
          else
            const SizedBox(height: 38),
          const Spacer(),
          for (var i = 1; i <= steps; i++)
            AnimatedContainer(
              duration: kFast,
              margin: const EdgeInsets.only(left: 5),
              width: 18,
              height: 3,
              decoration: BoxDecoration(
                color: i <= step ? AppColors.accent : AppColors.darkSurface,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small Mongolian flag for the +976 box (emoji flags don't show everywhere).
class MongolianFlag extends StatelessWidget {
  const MongolianFlag({super.key});

  @override
  Widget build(BuildContext context) {
    const red = Color(0xFFDA2032), blue = Color(0xFF015197);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: const SizedBox(
        width: 22,
        height: 15,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: red,
                child: Center(
                  child: Icon(Icons.circle, size: 4, color: Color(0xFFFFD900)),
                ),
              ),
            ),
            Expanded(child: ColoredBox(color: blue)),
            Expanded(child: ColoredBox(color: red)),
          ],
        ),
      ),
    );
  }
}
