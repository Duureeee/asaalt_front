import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final Profile p = AppScope.read(context).profile;
  late final first = TextEditingController(text: p.firstName);
  late final last = TextEditingController(text: p.lastName);
  late final phone = TextEditingController(text: p.phone);
  late final email = TextEditingController(text: p.email);
  late final address = TextEditingController(text: p.address);
  late final city = TextEditingController(text: p.city);
  late final district = TextEditingController(text: p.district);
  late final zip = TextEditingController(text: p.zip);

  @override
  void dispose() {
    for (final c in [first, last, phone, email, address, city, district, zip]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final state = AppScope.read(context);
    state.update(() {
      p
        ..firstName = first.text.trim()
        ..lastName = last.text.trim()
        ..phone = phone.text.trim()
        ..email = email.text.trim()
        ..address = address.text.trim()
        ..city = city.text.trim()
        ..district = district.text.trim()
        ..zip = zip.text.trim();
      state.drivers.first
        ..name = p.fullName
        ..contact = p.email;
    });
    showToast(context, 'Хадгаллаа');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final me = AppScope.of(context).drivers.first;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Бүртгэл'),
        actions: [AppBarTextAction('ХАДГАЛАХ', onPressed: _save)],
      ),
      body: ListView(
        children: [
          const GroupLabel('ХУВИЙН МЭДЭЭЛЭЛ'),
          Center(
            child: EditableAvatar(
              onEdit: () => showToast(context, 'Зураг оруулах тун удахгүй'),
              child: PersonAvatar(driver: me, size: 96),
            ),
          ),
          const SizedBox(height: 12),
          UnderlineField(controller: first, hint: 'Нэр'),
          UnderlineField(controller: last, hint: 'Овог'),
          UnderlineField(
            controller: phone,
            hint: 'Утасны дугаар',
            keyboardType: TextInputType.phone,
            // The number you signed in with is the account itself.
            readOnly: AppScope.of(context).auth?.signedIn ?? false,
          ),
          UnderlineField(
            controller: email,
            hint: 'И-мэйл',
            keyboardType: TextInputType.emailAddress,
          ),
          UnderlineField(controller: address, hint: 'Хаяг'),
          UnderlineField(controller: city, hint: 'Хот / Аймаг'),
          UnderlineField(controller: district, hint: 'Дүүрэг / Сум'),
          UnderlineField(
            controller: zip,
            hint: 'Шуудангийн код',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
