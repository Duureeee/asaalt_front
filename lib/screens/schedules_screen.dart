import 'package:flutter/material.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// "08 Schedules + cold start": the cold-weather auto start and the
/// weekly remote starts.
class SchedulesScreen extends StatelessWidget {
  const SchedulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            ScreenHeader(
              title: 'Хуваарь',
              trailing: Tooltip(
                message: 'Хуваарь нэмэх',
                child: Material(
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: Ink(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: kAccentGradient,
                    ),
                    child: InkWell(
                      onTap: () => showScheduleSheet(context),
                      child: const SizedBox.square(
                        dimension: 40,
                        child: Icon(
                          LucideIcons.plus,
                          color: AppColors.onAccent,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _ColdStartCard(state: state),
            const GroupLabel('Долоо хоногийн хуваарь'),
            if (state.schedules.isEmpty)
              const AppCard(
                child: Text(
                  'Хуваарь алга. Дээрх + товчоор нэмнэ үү.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            for (final s in state.schedules)
              AnimatedOpacity(
                duration: kFast,
                opacity: s.enabled ? 1 : 0.45,
                child: AppCard(
                  onTap: () => showScheduleSheet(context, existing: s),
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            formatTimeOfDay(s.time),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '${s.minutes} мин',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Switch(
                            value: s.enabled,
                            onChanged: (v) => state.update(() => s.enabled = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var d = 1; d <= 7; d++)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _DayChip(
                                label: weekdayShort[d - 1],
                                on: s.days.contains(d),
                              ),
                            ),
                        ],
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

/// Weekday badge: orange when the schedule runs that day.
class _DayChip extends StatelessWidget {
  const _DayChip({required this.label, required this.on});
  final String label;
  final bool on;
  static const size = 30.0;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: kFast,
      width: size,
      height: size * 0.82,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? AppColors.accentSoft : AppColors.dark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: on
              ? AppColors.accent.withValues(alpha: 0.35)
              : AppColors.stroke,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: on ? AppColors.accent : AppColors.muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// "Хүйтэнд автоматаар асаах" with its temperature slider.
class _ColdStartCard extends StatelessWidget {
  const _ColdStartCard({required this.state});
  final AppState state;

  // The slider runs from mild (left) to very cold (right), as designed.
  static const _warmest = 5.0, _coldest = 40.0;
  static const _steps = 7;

  @override
  Widget build(BuildContext context) {
    final threshold = state.coldStartThreshold;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kRadius),
        border: Border.all(color: AppColors.blue.withValues(alpha: 0.18)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF16304A), Color(0xFF101C29)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TileIcon(
                LucideIcons.snowflake,
                color: AppColors.blue,
                background: Color(0x267CC8FF),
                size: 34,
              ),
              const Spacer(),
              Switch(
                value: state.coldStart,
                onChanged: (v) => state.update(() => state.coldStart = v),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text('Хүйтэнд автоматаар асаах', style: AppText.h3),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
              children: [
                const TextSpan(text: 'Гадаа '),
                TextSpan(
                  text: state.temp(threshold),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: '-аас хүйтэн бол ${state.runtimeMinutes} минут асаана',
                ),
              ],
            ),
          ),
          AnimatedOpacity(
            duration: kFast,
            opacity: state.coldStart ? 1 : 0.45,
            child: IgnorePointer(
              ignoring: !state.coldStart,
              child: Padding(
                padding: const EdgeInsets.only(top: 6, right: 6),
                child: Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackShape: const RectangularSliderTrackShape(),
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 9,
                        ),
                      ),
                      child: SizedBox(
                        height: 32,
                        child: Slider(
                          value: (-threshold).toDouble().clamp(
                            _warmest,
                            _coldest,
                          ),
                          min: _warmest,
                          max: _coldest,
                          divisions: _steps,
                          onChanged: (v) => state.update(
                            () => state.coldStartThreshold = -v.round(),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i <= _steps; i++)
                          Builder(
                            builder: (_) {
                              final t =
                                  -(_warmest +
                                          (_coldest - _warmest) * i / _steps)
                                      .round();
                              final on = t == threshold;
                              return Text(
                                '$t°'.replaceFirst('-', '−'),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: on ? AppColors.text : AppColors.muted,
                                  fontWeight: on
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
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
                color: AppColors.dark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.stroke),
              ),
              child: Text(
                formatTimeOfDay(time),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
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
                      borderRadius: BorderRadius.circular(10),
                      color: days.contains(d)
                          ? AppColors.accentSoft
                          : AppColors.dark,
                      border: Border.all(
                        color: days.contains(d)
                            ? AppColors.accent.withValues(alpha: 0.5)
                            : AppColors.stroke,
                      ),
                    ),
                    child: Text(
                      weekdayShort[d - 1],
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: days.contains(d)
                            ? AppColors.accent
                            : AppColors.muted,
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
              SizedBox(
                width: 150,
                child: GradientButton(
                  label: 'Хадгалах',
                  height: 48,
                  onPressed: days.isEmpty ? null : _save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
