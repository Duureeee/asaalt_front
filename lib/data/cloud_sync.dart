// Loads the signed-in user's data into AppState and saves their changes.
//
// Saving: AppState calls [changed] whenever anything changes. A moment later
// every record is rebuilt and compared with what was last saved, and only
// the records that differ are written. Engine, battery and other live
// readings are not in the records, so they never cause a write.

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../app_state.dart';
import 'codec.dart';
import 'store.dart';

class CloudSync {
  CloudSync(
    this.store,
    this.uid, {
    this.phone,
    this.delay = const Duration(seconds: 1),
  });

  final DataStore store;
  final String uid;

  /// The signed-in phone number, registered so others can share with it.
  final String? phone;
  final Duration delay;

  AppState? _state;
  Timer? _timer;

  /// The JSON last written (or loaded) per record, to skip unchanged ones.
  String? _savedUser;
  final _savedVehicles = <String, String>{};

  /// True once the user's data is loaded; nothing is saved before that.
  bool get ready => _state != null;

  /// Loads the user's records into [s]. The first time, the user starts
  /// with no cars and links their own.
  Future<void> start(AppState s) async {
    final phone = this.phone;
    if (phone != null) _write(store.registerPhone(phone, uid));
    final user = await store.loadUser(uid);
    final cars = await store.loadVehicles(uid);
    if (user == null && cars.isEmpty) {
      _seed(s);
    } else {
      if (user != null) applyUserMap(s, user);
      final loaded = <Vehicle>[];
      for (final (id, m) in cars) {
        if (m['deviceId'] is! String) {
          // A sample car from older app versions: real cars only now.
          if (m['ownerUid'] == uid) _write(store.deleteVehicle(id));
          continue;
        }
        final names = m['memberNames'] is Map ? m['memberNames'] as Map : {};
        final members = m['memberUids'] is List ? m['memberUids'] as List : [];
        loaded.add(
          vehicleFromMap(id, m)
            ..sharedWithMe = m['ownerUid'] != uid
            ..ownerUid = m['ownerUid'] as String?
            ..members = {
              for (final u in members)
                if (u is String) u: '${names[u] ?? ''}',
            },
        );
      }
      final me = s.drivers.firstWhere((d) => d.isMe);
      final events = <ActivityEvent>[];
      for (final v in loaded) {
        for (final m in await store.loadEvents(v.id)) {
          final e = eventFromMap(m, v, me);
          if (e != null) events.add(e);
        }
      }
      events.sort((a, b) => b.time.compareTo(a.time));
      s.replaceCloudData(loaded, events);
      _savedUser = _json(userToMap(s));
      for (final v in loaded) {
        _savedVehicles[v.id] = _json(vehicleToMap(v));
      }
    }
    _state = s;
    _flush();
  }

  /// First sign-in: no cars yet (the user links one), no history and no
  /// made-up schedules.
  void _seed(AppState s) {
    s.schedules.clear();
    s.clearSampleProfile();
    s.replaceCloudData(const [], const []);
  }

  void changed() {
    if (!ready) return;
    _timer?.cancel();
    _timer = Timer(delay, _flush);
  }

  /// Saves an event right away (after any unsaved car, which it belongs to).
  void logged(ActivityEvent e) {
    if (!ready) return;
    _flush();
    _write(store.addEvent(e.vehicle.id, eventToMap(e)));
  }

  void _flush() {
    _timer?.cancel();
    final s = _state;
    if (s == null) return;
    final user = _json(userToMap(s));
    if (user != _savedUser) {
      _savedUser = user;
      _write(store.saveUser(uid, userToMap(s)));
    }
    for (final v in s.vehicles) {
      final data = vehicleToMap(v);
      final json = _json(data);
      final before = _savedVehicles[v.id];
      if (json == before) continue;
      _savedVehicles[v.id] = json;
      _write(
        store.saveVehicle(v.id, {
          ...data,
          // A new car belongs to whoever adds it.
          if (before == null) 'ownerUid': uid,
          if (before == null) 'memberUids': [uid],
        }),
      );
    }
  }

  void _write(Future<void> f) =>
      f.catchError((Object e) => debugPrint('[cloud] save failed: $e'));

  /// Saves anything still waiting. Call before signing out.
  void flushNow() => _flush();

  void dispose() {
    _timer?.cancel();
    _state = null;
  }
}

String _json(Map<String, Object?> m) => _canon(m).toString();

/// Same data → same text, whatever the map order. DateTimes print exactly.
Object? _canon(Object? x) => switch (x) {
  Map m => {
    for (final k in (m.keys.map((k) => '$k').toList()..sort())) k: _canon(m[k]),
  },
  List l => [for (final e in l) _canon(e)],
  DateTime d => d.toUtc().toIso8601String(),
  _ => x,
};
