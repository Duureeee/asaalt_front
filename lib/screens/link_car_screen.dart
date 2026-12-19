import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding/welcome_screen.dart';

/// Links a car by its module ID (the modem's IMEI, shown on the module's
/// console). The car must answer before it is added. Shown after sign-in
/// while the account has no car, and from the car list for more cars.
class LinkCarScreen extends StatefulWidget {
  const LinkCarScreen({super.key, this.first = false});

  /// No car yet: there is no way back, only linking or signing out.
  final bool first;

  @override
  State<LinkCarScreen> createState() => _LinkCarScreenState();
}

class _LinkCarScreenState extends State<LinkCarScreen> {
  final name = TextEditingController(text: 'Миний машин');
  final device = TextEditingController();
  final invite = TextEditingController();
  bool _busy = false;
  String? _error;

  /// false: my own car, by its IMEI. true: someone shared theirs (code).
  bool _byCode = false;

  @override
  void dispose() {
    name.dispose();
    device.dispose();
    invite.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    final id = device.text.replaceAll(' ', '').trim();
    if (id.isEmpty) {
      setState(() => _error = 'Төхөөрөмжийн ID-г оруулна уу');
      return;
    }
    final state = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await state.linkCar(
      name.text.trim().isEmpty ? 'Миний машин' : name.text.trim(),
      id,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null && !widget.first) {
      showToast(context, 'Машин холбогдлоо', icon: Icons.link);
      Navigator.pop(context);
    }
    // First car: the root screen switches to the app by itself.
  }

  Future<void> _join() async {
    final code = invite.text.trim();
    if (code.length != 6) {
      setState(() => _error = '6 оронтой урилгын кодоо оруулна уу');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await AppScope.read(context).joinWithCode(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null && !widget.first) {
      showToast(context, 'Машинд нэгдлээ', icon: Icons.group_add);
      Navigator.pop(context);
    }
  }

  Future<void> _signOut() async {
    await AppScope.read(context).auth?.signOut();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.first,
        title: const Text('Машинаа холбох'),
        actions: [
          if (widget.first)
            TextButton(onPressed: _signOut, child: const Text('Гарах')),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Icon(Icons.directions_car, size: 64, color: AppColors.accent),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Төхөөрөмжийн ID')),
                ButtonSegment(value: true, label: Text('Урилгын код')),
              ],
              selected: {_byCode},
              onSelectionChanged: (s) => setState(() {
                _byCode = s.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 16),
            Text(
              _byCode
                  ? 'Машины эзэмшигчээс авсан 6 оронтой урилгын кодыг оруулна уу.'
                  : 'Машиндаа суурилуулсан төхөөрөмжийн ID-г оруулна уу. '
                        'Машин хариу өгсний дараа холбогдоно.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            if (_byCode)
              TextField(
                controller: invite,
                textCapitalization: TextCapitalization.characters,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Урилгын код',
                  border: UnderlineInputBorder(),
                ),
                onSubmitted: (_) => _busy ? null : _join(),
              ),
            if (!_byCode) ...[
              TextField(
                controller: name,
                decoration: const InputDecoration(
                  labelText: 'Машины нэр',
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: device,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Төхөөрөмжийн ID (IMEI)',
                  hintText: '15 оронтой дугаар',
                  border: UnderlineInputBorder(),
                ),
                onSubmitted: (_) => _busy ? null : _link(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: AppColors.red)),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : (_byCode ? _join : _link),
              child: _busy
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Машинтай холбогдож байна…'),
                      ],
                    )
                  : Text(_byCode ? 'Нэгдэх' : 'Холбох'),
            ),
          ],
        ),
      ),
    );
  }
}
