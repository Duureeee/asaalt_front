import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Weekly remote starts plus the cold-weather auto start.
class SchedulesScreen extends StatelessWidget {
  const SchedulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Хуваарьт асаалт')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showScheduleSheet(context),
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Хуваарь нэмэх'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 96),
        children: [
          const GroupLabel('ДОЛОО ХОНОГИЙН ХУВААРЬ'),
          if (state.schedules.isEmpty)
            const AppCard(
              child: Text(
                'Хуваарь алга. Доорх товчоор нэмнэ үү.',
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          for (final s in state.schedules)
            AppCard(
              onTap: () => showScheduleSheet(context, existing: s),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: kFast,
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w600,
                            color: s.enabled ? AppColors.text : AppColors.muted,
                          ),
                          child: Text(formatTimeOfDay(s.time)),
                        ),
                        Text(
                          '${describeDays(s.days)} · ${s.minutes} минут',
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: s.enabled,
                    onChanged: (v) => state.update(() => s.enabled = v),
                  ),
                ],
              ),
            ),
          const GroupLabel('ЦАГ АГААР'),
          GroupCard(
            children: [
              ToggleTile(
                icon: Icons.ac_unit,
                title: 'Хүйтэнд автоматаар асаах',
                subtitle:
                    'Гадаа ${state.temp(state.coldStartThreshold)}-аас хүйтэн '
                    'бол ${state.runtimeMinutes} минут асаана',
                value: state.coldStart,
                onChanged: (v) => state.update(() => state.coldStart = v),
              ),
              if (state.coldStart)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      const Text('Босго'),
                      Expanded(
                        child: Slider(
                          value: state.coldStartThreshold.toDouble(),
                          min: -40,
                          max: -5,
                          divisions: 7,
                          label: state.temp(state.coldStartThreshold),
                          onChanged: (v) => state.update(
                            () => state.coldStartThreshold = v.round(),
                          ),
                        ),
                      ),
                      Text(
                        state.temp(state.coldStartThreshold),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showScheduleSheet(
  BuildContext context, {
  StartSchedule? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ScheduleSheet(existing: existing),
  );
}

class _ScheduleSheet extends StatefulWidget {
  const _ScheduleSheet({this.existing});
  final StartSchedule? existing;

  @override
  State<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<_ScheduleSheet> {
  late TimeOfDay time =
      widget.existing?.time ?? const TimeOfDay(hour: 7, minute: 30);
  late Set<int> days = Set.of(widget.existing?.days ?? {1, 2, 3, 4, 5});
  late int minutes = widget.existing?.minutes ?? 15;

  void _save() {
    if (days.isEmpty) return;
    final state = AppScope.read(context);
    state.update(() {
      final s = widget.existing;
      if (s == null) {
        state.schedules.add(
          StartSchedule(time: time, days: days, minutes: minutes),
        );
      } else {
        s
          ..time = time
          ..days = days
          ..minutes = minutes;
      }
      state.schedules.sort(
        (a, b) => (a.time.hour * 60 + a.time.minute).compareTo(
          b.time.hour * 60 + b.time.minute,
        ),
      );
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            editing ? 'Хуваарь засах' : 'Шинэ хуваарь',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: time,
                builder: (ctx, child) => MediaQuery(
                  data: MediaQuery.of(ctx)
                      .copyWith(alwaysUse24HourFormat: true),
                  child: child!,
                ),
              );
              if (picked != null) setState(() => time = picked);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                formatTimeOfDay(time),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Өдрүүд', style: TextStyle(color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var d = 1; d <= 7; d++)
                GestureDetector(
                  onTap: () => setState(
                    () => days.contains(d) ? days.remove(d) : days.add(d),
                  ),
                  child: AnimatedContainer(
                    duration: kFast,
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: days.contains(d)
                          ? AppColors.accent
                          : AppColors.background,
                    ),
                    child: Text(
                      weekdayShort[d - 1],
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: days.contains(d) ? Colors.white : AppColors.text,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Ажиллах хугацаа',
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 8),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: [
              for (final m in [5, 10, 15, 20, 30])
                ButtonSegment(value: m, label: Text('$m')),
            ],
            selected: {minutes},
            onSelectionChanged: (s) => setState(() => minutes = s.first),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (editing)
                TextButton(
                  onPressed: () {
                    final state = AppScope.read(context);
                    state.update(() => state.schedules.remove(widget.existing));
                    Navigator.pop(context);
                  },
                  child: const Text(
                    'Устгах',
                    style: TextStyle(color: AppColors.red),
                  ),
                ),
              const Spacer(),
              FilledButton(
                onPressed: days.isEmpty ? null : _save,
                child: const Text('Хадгалах'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
