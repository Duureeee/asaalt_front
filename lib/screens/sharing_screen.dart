import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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

  static Widget _roleBadge(DriverRole role) {
    final owner = role == DriverRole.owner;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: owner ? AppColors.accentSoft : AppColors.dark,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: owner
              ? AppColors.accent.withValues(alpha: 0.35)
              : AppColors.stroke,
        ),
      ),
      child: Text(
        switch (role) {
          DriverRole.owner => 'Эзэмшигч',
          DriverRole.family => 'Гэр бүл',
          DriverRole.guest => 'Зочин',
        },
        style: TextStyle(
          color: owner ? AppColors.accent : AppColors.text,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final v = state.vehicle;
    final count = state.realCarsOnly
        ? v.members.length.clamp(1, 999)
        : state.drivers.length;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ScreenHeader(title: 'Хуваалцах'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: state.refreshMembers,
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    _CarBanner(vehicle: v, drivers: count),
                    // Signed in: who really has access to each car (from the
                    // database).
                    if (state.realCarsOnly)
                      for (final car in state.vehicles)
                        _CarAccess(vehicle: car),
                    if (!state.realCarsOnly) ...[
                      const GroupLabel('Жолоочид'),
                      GroupCard(
                        children: [
                          for (final d in state.drivers)
                            InkWell(
                              onTap: d.isMe
                                  ? null
                                  : () => showAddDriverSheet(
                                      context,
                                      existing: d,
                                    ),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  12,
                                  12,
                                ),
                                child: Row(
                                  children: [
                                    PersonAvatar(driver: d, size: 40),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            d.isMe ? '${d.name} (Та)' : d.name,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            d.role == DriverRole.guest
                                                ? '1 өдрийн түр эрх'
                                                : d.contact,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: d.role == DriverRole.guest
                                                  ? AppColors.amber
                                                  : AppColors.muted,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    _roleBadge(d.role),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const AppCard(
                      padding: EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        children: [
                          _RoleNote(
                            icon: LucideIcons.users,
                            role: 'Гэр бүл',
                            text: 'асаах, унтраах, түгжих, тайлах',
                          ),
                          SizedBox(height: 10),
                          _RoleNote(
                            icon: LucideIcons.clock,
                            role: 'Зочин',
                            text: '1 өдрийн түр эрх, дараа нь автоматаар хаагдана',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: GradientButton(
                label: 'Жолооч урих',
                icon: LucideIcons.plus,
                onPressed: () => showAddDriverSheet(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Prius · 8831 / 3 жолооч эрхтэй" with the car's photo.
class _CarBanner extends StatelessWidget {
  const _CarBanner({required this.vehicle, required this.drivers});
  final Vehicle vehicle;
  final int drivers;

  @override
  Widget build(BuildContext context) {
    final v = vehicle;
    final photo = v.photo;
    final fallback = Align(
      alignment: const Alignment(1.6, 0),
      child: Opacity(
        opacity: 0.6,
        child: RotatedBox(
          quarterTurns: 1,
          child: Image.asset('assets/car_top.png', height: 150),
        ),
      ),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 74,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: 180,
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(
                  colors: [Colors.transparent, Colors.white],
                  stops: [0, 0.45],
                ).createShader(r),
                blendMode: BlendMode.dstIn,
                child: photo != null
                    ? Image.memory(photo, fit: BoxFit.cover)
                    : PhotoBackdrop(
                        asset: 'assets/car.jpg',
                        fallback: fallback,
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    v.deviceId == null ? v.name : '${v.name} · ${v.deviceId}',
                    style: AppText.h3,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$drivers жолооч эрхтэй',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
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

class _RoleNote extends StatelessWidget {
  const _RoleNote({required this.icon, required this.role, required this.text});
  final IconData icon;
  final String role;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
              children: [
                TextSpan(
                  text: role,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: ' — $text'),
              ],
            ),
          ),
        ),
      ],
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
              showToast(ctx, 'Хууллаа', icon: LucideIcons.copy);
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
        GroupLabel(v.name),
        GroupCard(
          children: [
            ListTile(
              leading: const Icon(LucideIcons.shieldCheck, size: 19),
              title: Text(mine ? 'Та (эзэмшигч)' : 'Эзэмшигч'),
              subtitle: mine ? null : const Text('Танд хуваалцсан машин'),
            ),
            for (final e in others.entries)
              ListTile(
                leading: const Icon(LucideIcons.userRound, size: 19),
                title: Text(e.value.isEmpty ? 'Нэргүй хэрэглэгч' : e.value),
                trailing: mine
                    ? IconButton(
                        tooltip: 'Эрхийг хасах',
                        icon: const Icon(
                          LucideIcons.userMinus,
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
                leading: const Icon(
                  LucideIcons.userPlus,
                  color: AppColors.accent,
                  size: 19,
                ),
                title: const Text('Урилгын код үүсгэх'),
                onTap: () => _invite(context),
              )
            else
              ListTile(
                leading: const Icon(
                  LucideIcons.logOut,
                  color: AppColors.red,
                  size: 19,
                ),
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
          UnderlineField(controller: name, hint: 'Нэр'),
          UnderlineField(controller: contact, hint: 'И-мэйл эсвэл утас'),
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
              SizedBox(
                width: 150,
                child: GradientButton(
                  label: editing ? 'Хадгалах' : 'Урих',
                  height: 48,
                  busy: _busy,
                  onPressed: _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
