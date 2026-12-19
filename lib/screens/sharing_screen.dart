import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

const _avatarColors = [
  Color(0xFFE07A5F),
  Color(0xFF81B29A),
  Color(0xFF9B5DE5),
  Color(0xFFF2A72E),
  Color(0xFF3D5A80),
];

/// Bottom sheet to invite a new driver, or edit [existing].
Future<void> showAddDriverSheet(BuildContext context, {Driver? existing}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DriverSheet(existing: existing),
  );
}

class SharingScreen extends StatefulWidget {
  const SharingScreen({super.key});

  @override
  State<SharingScreen> createState() => _SharingScreenState();
}

class _SharingScreenState extends State<SharingScreen> {
  @override
  void initState() {
    super.initState();
    // Someone may have joined with an invite code since the app started.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.read(context).refreshMembers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Хуваалцах'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Жолооч нэмэх',
            onPressed: () => showAddDriverSheet(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: state.refreshMembers,
        child: ListView(
          children: [
            // Signed in: who really has access to each car (from the database).
            if (state.realCarsOnly)
              for (final v in state.vehicles) _CarAccess(vehicle: v),
            if (!state.realCarsOnly) ...[
              const GroupLabel('ЖОЛООЧИД'),
              GroupCard(
                children: [
                  for (final d in state.drivers)
                    InkWell(
                      onTap: d.isMe
                          ? null
                          : () => showAddDriverSheet(context, existing: d),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                            child: Row(
                              children: [
                                PersonAvatar(driver: d, size: 50),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        d.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(d.contact),
                                      Text(
                                        d.role.label,
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!d.isMe)
                                  const Icon(
                                    Icons.chevron_right,
                                    color: AppColors.muted,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(28, 4, 28, 0),
                child: Text(
                  'Гэр бүл: асаах, унтраах, түгжих, тайлах. Зочин: 1 өдрийн түр эрх.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One car: who can use it. The owner invites (code) and removes people;
/// someone it was shared with can leave it.
class _CarAccess extends StatelessWidget {
  const _CarAccess({required this.vehicle});
  final Vehicle vehicle;

  Future<void> _invite(BuildContext context) async {
    final state = AppScope.read(context);
    final code = await state.createInvite(vehicle).catchError((Object e) {
      debugPrint('[invite] $e');
      return null;
    });
    if (!context.mounted) return;
    if (code == null) {
      showToast(context, 'Урилга үүсгэж чадсангүй');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Урилгын код'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectableText(
              code,
              style: const TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '"${vehicle.name}" машинд нэгдэхийн тулд тэр хүн апп-даа '
              '"Урилгын код" хэсэгт энэ кодыг оруулна. 24 цагийн дараа '
              'хүчингүй болно.',
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              showToast(ctx, 'Хууллаа', icon: Icons.copy);
            },
            child: const Text('Хуулах'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Болсон'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    String text,
    Future<void> Function() action,
  ) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Тийм'),
          ),
        ],
      ),
    );
    if (yes == true) await action();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = vehicle;
    final mine = !v.sharedWithMe;
    final others = {
      for (final e in v.members.entries)
        if (e.key != v.ownerUid) e.key: e.value,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupLabel(v.name.toUpperCase()),
        GroupCard(
          children: [
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(mine ? 'Та (эзэмшигч)' : 'Эзэмшигч'),
              subtitle: mine ? null : const Text('Танд хуваалцсан машин'),
            ),
            for (final e in others.entries)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(e.value.isEmpty ? 'Нэргүй хэрэглэгч' : e.value),
                trailing: mine
                    ? IconButton(
                        tooltip: 'Эрхийг хасах',
                        icon: const Icon(
                          Icons.person_remove_outlined,
                          color: AppColors.red,
                        ),
                        onPressed: () => _confirm(
                          context,
                          '${e.value.isEmpty ? 'Энэ хэрэглэгч' : e.value}-ийн '
                          'эрхийг хасах уу?',
                          () => state.removeMember(v, e.key),
                        ),
                      )
                    : null,
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.group_add, color: AppColors.accent),
                title: const Text('Урилгын код үүсгэх'),
                onTap: () => _invite(context),
              )
            else
              ListTile(
                leading: const Icon(Icons.logout, color: AppColors.red),
                title: const Text('Энэ машинаас гарах'),
                onTap: () => _confirm(
                  context,
                  '"${v.name}" машинаас гарах уу? Дахин нэгдэхэд шинэ урилга '
                  'хэрэгтэй.',
                  () => state.leaveCar(v),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _DriverSheet extends StatefulWidget {
  const _DriverSheet({this.existing});
  final Driver? existing;

  @override
  State<_DriverSheet> createState() => _DriverSheetState();
}

class _DriverSheetState extends State<_DriverSheet> {
  late final name = TextEditingController(text: widget.existing?.name);
  late final contact = TextEditingController(text: widget.existing?.contact);
  late DriverRole role = widget.existing?.role ?? DriverRole.family;

  @override
  void dispose() {
    name.dispose();
    contact.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _save() async {
    if (name.text.trim().isEmpty || contact.text.trim().isEmpty) {
      showToast(context, 'Нэр болон холбоо барих мэдээллээ оруулна уу');
      return;
    }
    final state = AppScope.read(context);
    final existing = widget.existing;
    final d =
        existing ??
        Driver(
          name: '',
          contact: '',
          role: role,
          color: _avatarColors[state.drivers.length % _avatarColors.length],
        );
    final newContact = contact.text.trim();
    // Signed in: sharing gives the person's own account access to your cars.
    if (state.canShare &&
        (existing == null || existing.contact != newContact)) {
      setState(() => _busy = true);
      if (existing != null) await state.unshare(existing);
      final r = await state.shareWith(newContact);
      if (!mounted) return;
      setState(() => _busy = false);
      if (r.error != null) {
        showToast(context, r.error!);
        return;
      }
      d.uid = r.uid;
    }
    if (!mounted) return;
    state.update(() {
      d
        ..name = name.text.trim()
        ..contact = newContact
        ..role = role;
      if (existing == null) state.drivers.add(d);
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            editing ? 'Жолооч засах' : 'Жолооч нэмэх',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            decoration: const InputDecoration(
              labelText: 'Нэр',
              border: UnderlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: contact,
            decoration: const InputDecoration(
              labelText: 'И-мэйл эсвэл утас',
              border: UnderlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Эрх', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 6),
          SegmentedButton<DriverRole>(
            segments: const [
              ButtonSegment(value: DriverRole.family, label: Text('Гэр бүл')),
              ButtonSegment(value: DriverRole.guest, label: Text('Зочин')),
              ButtonSegment(value: DriverRole.owner, label: Text('Эзэмшигч')),
            ],
            selected: {role},
            onSelectionChanged: (s) => setState(() => role = s.first),
          ),
          const SizedBox(height: 6),
          Text(switch (role) {
            DriverRole.owner => 'Бүх эрхтэй.',
            DriverRole.family => 'Асаах, унтраах, түгжих, тайлах.',
            DriverRole.guest => '1 өдрийн түр эрх.',
          }, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 20),
          Row(
            children: [
              if (editing)
                TextButton(
                  onPressed: () {
                    final state = AppScope.read(context);
                    state.unshare(widget.existing!);
                    state.update(() => state.drivers.remove(widget.existing));
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Устгах',
                    style: TextStyle(color: AppColors.red),
                  ),
                ),
              const Spacer(),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(editing ? 'Хадгалах' : 'Урих'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
