import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../shell.dart';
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
  final _collapsed = <String>{};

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
    final groups = <String, List<ActivityEvent>>{};
    for (final e in events) {
      groups.putIfAbsent(_groupOf(e.time), () => []).add(e);
    }
    return Scaffold(
      appBar: AppBar(leading: const MenuButton(), title: const Text('Түүх')),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final f in _Filter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.label),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                      showCheckmark: false,
                      selectedColor: AppColors.accent,
                      backgroundColor: AppColors.card,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      labelStyle: TextStyle(
                        color: _filter == f
                            ? AppColors.onAccent
                            : AppColors.text,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: kFast,
              child: events.isEmpty
                  ? const EmptyState(
                      key: ValueKey('empty'),
                      icon: Icons.inbox_outlined,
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
                                InkWell(
                                  onTap: () => setState(
                                    () => _collapsed.contains(entry.key)
                                        ? _collapsed.remove(entry.key)
                                        : _collapsed.add(entry.key),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      28,
                                      12,
                                      20,
                                      8,
                                    ),
                                    child: Row(
                                      children: [
                                        Text(
                                          entry.key,
                                          style: const TextStyle(
                                            color: AppColors.muted,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        const Spacer(),
                                        AnimatedRotation(
                                          turns: _collapsed.contains(entry.key)
                                              ? -0.25
                                              : 0,
                                          duration: kFast,
                                          child: const Icon(
                                            Icons.expand_more,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                AnimatedSize(
                                  duration: kFast,
                                  alignment: Alignment.topCenter,
                                  child: _collapsed.contains(entry.key)
                                      ? const SizedBox(width: double.infinity)
                                      : GroupCard(
                                          children: [
                                            for (final e in entry.value)
                                              _EventTile(event: e),
                                          ],
                                        ),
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
    );
  }
}

class _EventIcon extends StatelessWidget {
  const _EventIcon({required this.type, this.size = 42});
  final EventType type;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = eventColors(type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(eventIcon(type), color: fg, size: size * 0.5),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});
  final ActivityEvent event;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ActivityDetailScreen(event: event)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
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
                      fontSize: 15,
                      color: event.isAlert ? eventColors(event.type).$1 : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          event.vehicle.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (event.by != null) ...[
                        const SizedBox(width: 6),
                        PersonAvatar(driver: event.by!, size: 16),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${two(event.time.hour)}:${two(event.time.minute)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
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
                    const Icon(Icons.place_outlined, color: AppColors.muted),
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
                  child: FilledButton.icon(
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
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Хуваалцах'),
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
