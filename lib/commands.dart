import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_state.dart';
import 'car_link/car_link.dart';

typedef Notify = void Function(String message, IconData icon);

/// Runs vehicle commands with the user's confirmation and feedback
/// preferences, so Home and the controls overlay behave the same.
class CommandRunner {
  CommandRunner(this.context, this.notify);
  final BuildContext context;
  final Notify notify;

  AppState get _state => AppScope.read(context);

  Future<bool> _confirm(String what) async {
    if (!_state.commandConfirmation) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Баталгаажуулах'),
        content: Text('"$what" командыг илгээх үү?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Илгээх'),
          ),
        ],
      ),
    );
    return (ok ?? false) && context.mounted;
  }

  void _done(String message, IconData icon) {
    if (_state.vibrationConfirmation) HapticFeedback.mediumImpact();
    if (_state.audibleConfirmation) SystemSound.play(SystemSoundType.click);
    notify(message, icon);
  }

  /// True (and says why) when [v] can't be controlled right now: signed in,
  /// but the car isn't connected. SMS still works (smsFallback).
  bool _blocked(Vehicle v) {
    final why = _state.controlBlockReason(v);
    if (why == null) return false;
    notify(why, Icons.link_off);
    return true;
  }

  Future<void> toggleEngine(Vehicle v) async {
    if (_blocked(v)) return;
    if (_state.isLinked(v)) return _toggleRealCar(v);
    if (v.engineOn) {
      if (!await _confirm('Унтраах')) return;
      _state.stopEngine(v);
      _done('Хөдөлгүүр унтарлаа', Icons.power_off_outlined);
      return;
    }
    final blocked = _state.startBlockReason(v);
    if (blocked != null) {
      HapticFeedback.vibrate();
      notify(blocked, Icons.block);
      return;
    }
    if (!await _confirm('Асаах')) return;
    _state.startEngine(v);
    _done(
      'Хөдөлгүүр асав · ${_state.runtimeMinutes} мин',
      Icons.power_settings_new,
    );
  }

  /// Start/stop the real car module and report its answer.
  Future<void> _toggleRealCar(Vehicle v) async {
    if (v.sending != null) return;
    final stop = v.engineOn;
    if (!stop) {
      final blocked = _state.startBlockReason(v);
      if (blocked != null) {
        HapticFeedback.vibrate();
        notify(blocked, Icons.block);
        return;
      }
    }
    if (!await _confirm(stop ? 'Унтраах' : 'Асаах')) return;
    final state = _state;
    final result = await state.sendToCar(
      v,
      stop ? CarCommand.stop : CarCommand.start,
      minutes: stop ? null : state.runtimeMinutes,
    );
    if (!context.mounted) return;
    if (result.ok) {
      final minutes = result.reply?.minutes ?? state.runtimeMinutes;
      _done(
        stop ? 'Машин унтарлаа' : 'Машин асав · $minutes мин',
        stop ? Icons.power_off_outlined : Icons.power_settings_new,
      );
      return;
    }
    _report(result);
  }

  void _report(CommandResult result) {
    HapticFeedback.vibrate();
    final reply = result.reply;
    final (message, icon) = switch (result.outcome) {
      CommandOutcome.refused || CommandOutcome.startFailed => (
        startProblem(reply?.word ?? '', reply?.reason),
        Icons.block,
      ),
      CommandOutcome.stopFailed => (
        stopFailedText[0].toUpperCase() + stopFailedText.substring(1),
        Icons.warning_amber_rounded,
      ),
      CommandOutcome.expired => (
        'Командын хугацаа хэтэрсэн. Утасныхаа цагийг шалгана уу',
        Icons.schedule,
      ),
      CommandOutcome.noClock => (
        'Машины цаг тохироогүй байна. Түр хүлээгээд дахин оролдоно уу',
        Icons.schedule,
      ),
      CommandOutcome.busy => (
        'Машин өөр команд шалгаж байна. Дахин оролдоно уу',
        Icons.hourglass_top,
      ),
      CommandOutcome.badCommand => (
        'Машин командыг ойлгосонгүй',
        Icons.error_outline,
      ),
      CommandOutcome.noResponse => (
        'Машинаас хариу ирсэнгүй',
        Icons.portable_wifi_off,
      ),
      CommandOutcome.carOffline => (
        'Машин офлайн байна',
        Icons.cloud_off_outlined,
      ),
      CommandOutcome.notConnected || CommandOutcome.done => (
        'Сервертэй холбогдоогүй байна',
        Icons.cloud_off_outlined,
      ),
    };
    notify(message, icon);
  }

  /// No-internet fallback (PROTOCOL.md 6a): opens the SMS app to the car's
  /// SIM with `START ` / `STOP ` filled in. The user types the PIN; the app
  /// doesn't store it, since app-signed codes will replace the PIN later.
  Future<void> smsFallback(Vehicle v) async {
    if (v.simNumber.isEmpty) {
      notify(
        'Тохируулга → машин хэсэгт машины SIM дугаарыг оруулна уу',
        Icons.sim_card_outlined,
      );
      return;
    }
    final word = v.engineOn ? 'STOP' : 'START';
    final uri = Uri(
      scheme: 'sms',
      path: v.simNumber,
      query: 'body=${Uri.encodeComponent('$word ')}',
    );
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {}
    if (!opened && context.mounted) {
      notify('SMS апп нээж чадсангүй', Icons.sms_failed_outlined);
    }
  }

  Future<void> extend(Vehicle v) async {
    if (_blocked(v)) return;
    final state = _state;
    if (!state.isLinked(v)) {
      state.extendEngine(v);
      _done('5 минутаар сунгалаа', Icons.more_time);
      return;
    }
    if (v.sending != null) return;
    // `start` while running sets a new run time from now (max 30 min).
    final left = (v.engineRemaining.inSeconds / 60).ceil();
    final minutes = (left + 5).clamp(minRunMinutes, maxRunMinutes);
    if (minutes <= left) {
      notify('Хамгийн ихдээ $maxRunMinutes минут', Icons.more_time);
      return;
    }
    final result = await state.sendToCar(v, CarCommand.start, minutes: minutes);
    if (!context.mounted) return;
    if (result.ok) {
      _done('Дахиад ${result.reply?.minutes ?? minutes} мин', Icons.more_time);
    } else {
      _report(result);
    }
  }

  Future<void> setLocked(Vehicle v, bool lock) async {
    if (_blocked(v)) return;
    final state = _state;
    if (state.isLinked(v) && v.sending != null) return;
    if (!await _confirm(lock ? 'Түгжих' : 'Тайлах')) return;
    final icon = lock ? Icons.lock_outline : Icons.lock_open_outlined;
    if (!state.isLinked(v)) {
      state.setLocked(v, lock);
      _done(lock ? 'Хаалга түгжигдлээ' : 'Хаалга тайлагдлаа', icon);
      return;
    }
    // The module only presses the remote's button; it can't see the doors.
    final result = await state.sendToCar(
      v,
      lock ? CarCommand.lock : CarCommand.unlock,
    );
    if (!context.mounted) return;
    if (result.ok) {
      _done(lock ? 'Түгжих дохио илгээлээ' : 'Тайлах дохио илгээлээ', icon);
    } else {
      _report(result);
    }
  }

  /// Puts the car alarm on guard / off guard. Disarm also silences an alarm
  /// that is going off.
  Future<void> setArmed(Vehicle v, bool arm) async {
    if (_blocked(v)) return;
    final state = _state;
    if (state.isLinked(v) && v.sending != null) return;
    final icon = arm ? Icons.shield_outlined : Icons.remove_moderator_outlined;
    final message = arm ? 'Хамгаалалтад авлаа' : 'Хамгаалалтаас гаргалаа';
    if (!state.isLinked(v)) {
      state.setArmed(v, arm);
      _done(message, icon);
      return;
    }
    // No confirmation for disarm: during an alarm every second counts.
    if (arm && !await _confirm('Хамгаалалтад авах')) return;
    final result = await state.sendToCar(
      v,
      arm ? CarCommand.arm : CarCommand.disarm,
    );
    if (!context.mounted) return;
    if (result.ok) {
      _done(message, icon);
    } else {
      _report(result);
    }
  }

  /// Sounds the car's alarm relay for a short while (`siren,<ts>`).
  Future<void> siren(Vehicle v) async {
    if (_blocked(v)) return;
    final state = _state;
    if (!state.isLinked(v)) {
      state.siren(v);
      _done('Дуут дохио өгч байна', Icons.campaign_outlined);
      return;
    }
    if (v.sending != null) return;
    final result = await state.sendToCar(v, CarCommand.siren);
    if (!context.mounted) return;
    if (result.ok) {
      _done('Дуут дохио илгээлээ', Icons.campaign_outlined);
    } else {
      _report(result);
    }
  }
}
