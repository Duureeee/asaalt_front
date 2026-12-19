import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../theme.dart';

/// After the first sign-in: name and email. The root screen moves on once
/// the profile is saved.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  late final AppState _state = AppScope.read(context);
  late final first = TextEditingController(text: _state.profile.firstName);
  late final last = TextEditingController(text: _state.profile.lastName);
  late final email = TextEditingController(text: _state.profile.email);
  String? _error;

  @override
  void dispose() {
    first.dispose();
    last.dispose();
    email.dispose();
    super.dispose();
  }

  void _save() {
    final f = first.text.trim(), l = last.text.trim(), e = email.text.trim();
    if (f.isEmpty || l.isEmpty) {
      setState(() => _error = 'Овог, нэрээ оруулна уу');
      return;
    }
    if (e.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e)) {
      setState(() => _error = 'И-мэйл хаяг буруу байна');
      return;
    }
    _state.saveProfile(firstName: f, lastName: l, email: e);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Таны мэдээлэл'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.person_outline, size: 56, color: AppColors.accent),
            const SizedBox(height: 12),
            Text(
              _state.profile.phone,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: last,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Овог',
                border: UnderlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: first,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Нэр',
                border: UnderlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'И-мэйл (заавал биш)',
                border: UnderlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: AppColors.red)),
            ],
            const SizedBox(height: 28),
            FilledButton(onPressed: _save, child: const Text('Хадгалах')),
          ],
        ),
      ),
    );
  }
}
