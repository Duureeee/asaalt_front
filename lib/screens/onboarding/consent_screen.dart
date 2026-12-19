import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../theme.dart';
import 'phone_screen.dart';

/// Terms and privacy, accepted before signing up. The time is saved with
/// the account (users/{uid}.consent).
class ConsentScreen extends StatefulWidget {
  const ConsentScreen({super.key});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _agreed = false;

  void _next() {
    AppScope.read(context).consentAt = DateTime.now();
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const PhoneScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Үйлчилгээний нөхцөл')),
      body: SafeArea(
        child: Column(
          children: [
            const Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Text(_terms, style: TextStyle(height: 1.5)),
              ),
            ),
            CheckboxListTile(
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v ?? false),
              activeColor: AppColors.accent,
              checkColor: AppColors.onAccent,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                'Үйлчилгээний нөхцөл болон нууцлалын бодлогыг уншиж, '
                'зөвшөөрч байна',
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _agreed ? _next : null,
                  child: const Text('Үргэлжлүүлэх'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _terms = '''
Asaalt нь таны машиныг утаснаасаа алсаас асаах, унтраах, түгжих болон хамгаалах үйлчилгээ юм.

Бидний цуглуулах мэдээлэл
• Утасны дугаар: нэвтрэх, машинаа бусадтай хуваалцахад.
• Нэр, и-мэйл: таны профайлд.
• Машины мэдээлэл, үйлдлийн түүх, байршил: апп-д харуулахад.

Мэдээллийг хэрхэн хадгалах
• Firebase (Google)-ийн аюулгүй сервер дээр, зөвхөн та болон таны эрх олгосон хүмүүс харна.
• ПИН код зөвхөн таны утсанд хадгалагдана.
• Машины зураг зөвхөн таны утсанд хадгалагдана.

Аюулгүй байдал
• Машиныг хаалттай гараж, байранд хэзээ ч алсаас бүү асаа.
• Машин асаахаас өмнө хурдны хайрцаг "P" байрлалд, гар тоормос татсан эсэхийг шалгана уу.

Та бүртгэлээ хүссэн үедээ устгах эрхтэй.
''';
