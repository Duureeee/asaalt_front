import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

enum _Filter { all, alerts, commands }

extension on _Filter {
  String get label => switch (this) {
    _Filter.all => 'Бүгд',
    _Filter.alerts => 'Сэрэмжлүүлэг',
    _Filter.commands => 'Команд',
  };

  bool matches(ActivityEvent e) => switch (this) {
    _Filter.all => true,
    _Filter.alerts => e.type.isAlert,
    _Filter.commands => e.type.isCommand,
  };
}

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  _Filter _filter = _Filter.all;

  String _groupOf(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(DateTime(t.year, t.month, t.day)).inDays;
    if (diff == 0) return 'ӨНӨӨДӨР';
    if (diff == 1) return 'ӨЧИГДӨР';
    return '${t.year}.${two(t.month)}.${two(t.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final events = state.events.where(_filter.matches).toList();
    final alerts = state.events.where(_Filter.alerts.matches).length;
    final groups = <String, List<ActivityEvent>>{};
    for (final e in events) {
      groups.putIfAbsent(_groupOf(e.time), () => []).add(e);
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ScreenHeader(title: 'Түүх'),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in const [
                    _Filter.all,
                    _Filter.commands,
                    _Filter.alerts,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _FilterChip(
                        label: f.label,
                        selected: _filter == f,
                        count: f == _Filter.alerts ? alerts : 0,
                        onTap: () => setState(() => _filter = f),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: AnimatedSwitcher(
                duration: kFast,
                child: events.isEmpty
                    ? const EmptyState(
                        key: ValueKey('empty'),
                        icon: LucideIcons.inbox,
                        message: 'Мэдээлэл алга',
                      )
                    : ListView(
                        key: ValueKey(_filter),
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          for (final (i, entry) in groups.entries.indexed)
                            FadeInUp(
                              key: ValueKey(entry.key),
                              order: i,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  GroupLabel(entry.key),
                                  GroupCard(
                                    children: [
                                      for (final e in entry.value)
                                        _EventTile(event: e),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Бүгд" / "Команд" / "Сэрэмжлүүлэг ②".
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.count = 0,
  });
  final String label;
  final bool selected;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.text : AppColors.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? Colors.transparent : AppColors.stroke,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.background : AppColors.text,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EventIcon extends StatelessWidget {
  const _EventIcon({required this.type, this.size = 38});
  final EventType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = eventColors(type);
    return TileIcon(eventIcon(type), color: fg, background: bg, size: size);
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});
  final ActivityEvent event;

  @override
  Widget build(BuildContext context) {
    final by = event.by;
    final who = by == null
        ? null
        : by.isMe
        ? 'Та'
        : by.name.split(' ').first;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ActivityDetailScreen(event: event)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            // Someone else did it: their avatar, as in the design.
            if (by != null && !by.isMe)
              PersonAvatar(driver: by, size: 38)
            else
              _EventIcon(type: event.type),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                      color: event.isAlert ? eventColors(event.type).$1 : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [?who, event.vehicle.name].join(' · '),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${two(event.time.hour)}:${two(event.time.minute)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key, required this.event});
  final ActivityEvent event;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Дэлгэрэнгүй')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: AppCard(
              padding: EdgeInsets.zero,
              child: VehicleMap(
                vehicle: event.vehicle,
                location: event.location,
                interactive: true,
                zoom: 16,
              ),
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _EventIcon(type: event.type, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            '${event.vehicle.name} · ${formatStamp(event.time)}',
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      LucideIcons.mapPin,
                      color: AppColors.muted,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        event.address,
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                  ],
                ),
                if (event.by != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      PersonAvatar(driver: event.by!, size: 24),
                      const SizedBox(width: 10),
                      Text(event.by!.isMe ? 'Та' : event.by!.name),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: GradientButton(
                    label: 'Хуваалцах',
                    icon: LucideIcons.share2,
                    onPressed: () {
                      final p = event.location;
                      Clipboard.setData(
                        ClipboardData(
                          text:
                              '${event.vehicle.name}: ${event.address}\n'
                              'https://www.openstreetmap.org/?mlat=${p.latitude}&mlon=${p.longitude}',
                        ),
                      );
                      showToast(
                        context,
                        'Байршлын холбоосыг хуулсан',
                        icon: Icons.link,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
