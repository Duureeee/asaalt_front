// Turns app data into Firestore records and back.
//
// Only what the user typed or chose is saved. Live readings from the car
// (engine, battery, doors, alarm…) come from the car itself, so they stay out
// of the database.

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../app_state.dart';

DateTime? _date(Object? x) => switch (x) {
  Timestamp t => t.toDate(),
  DateTime d => d,
  _ => null,
};

T _enum<T extends Enum?>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v?.name == name) return v;
  }
  return fallback;
}

String _str(Object? x, [String fallback = '']) => x is String ? x : fallback;
int _int(Object? x, int fallback) => x is num ? x.toInt() : fallback;
bool _bool(Object? x, bool fallback) => x is bool ? x : fallback;

// ---------------------------------------------------------------- vehicles

/// `vehicles/{id}` without the owner fields, which the sync adds.
Map<String, Object?> vehicleToMap(Vehicle v) => {
  'name': v.name,
  'year': v.year,
  'make': v.make,
  'model': v.model,
  'serial': v.serial,
  'plate': v.plate,
  'vin': v.vin,
  'plan': v.plan,
  'color': v.color.toARGB32(),
  'deviceId': v.deviceId,
  'simNumber': v.simNumber,
  'lat': v.location.latitude,
  'lng': v.location.longitude,
  'address': v.address,
};

Vehicle vehicleFromMap(String id, Map<String, dynamic> m) {
  final lat = m['lat'], lng = m['lng'];
  return Vehicle(
    id: id,
    name: _str(m['name']),
    year: _str(m['year']),
    make: _str(m['make']),
    model: _str(m['model']),
    serial: _str(m['serial']),
    plate: _str(m['plate']),
    vin: _str(m['vin']),
    plan: _str(m['plan'], 'Премиум'),
    color: Color(_int(m['color'], 0xFF4A5A6A)),
    deviceId: m['deviceId'] is String ? m['deviceId'] as String : null,
    simNumber: _str(m['simNumber']),
    location: lat is num && lng is num
        ? LatLng(lat.toDouble(), lng.toDouble())
        : const LatLng(47.9186, 106.9177),
    address: _str(m['address'], 'Байршил тодорхойгүй'),
  );
}

// ------------------------------------------------------------------ events

/// `vehicles/{id}/events/{auto id}`.
Map<String, Object?> eventToMap(ActivityEvent e) => {
  'type': e.type.name,
  'time': e.time,
  'lat': e.location.latitude,
  'lng': e.location.longitude,
  'address': e.address,
  'byMe': e.by?.isMe ?? false,
};

/// Null when the record is unreadable (unknown type or no time).
ActivityEvent? eventFromMap(
  Map<String, dynamic> m,
  Vehicle vehicle,
  Driver? me,
) {
  final time = _date(m['time']);
  final type = _enum<EventType?>(EventType.values, m['type'], null);
  if (time == null || type == null) return null;
  final lat = m['lat'], lng = m['lng'];
  return ActivityEvent(
    vehicle: vehicle,
    type: type,
    time: time,
    location: lat is num && lng is num
        ? LatLng(lat.toDouble(), lng.toDouble())
        : vehicle.location,
    address: _str(m['address'], vehicle.address),
    by: m['byMe'] == true ? me : null,
  );
}

// ------------------------------------------------------- user and settings

Map<String, Object?> _driverToMap(Driver d) => {
  'name': d.name,
  'contact': d.contact,
  'role': d.role.name,
  'color': d.color.toARGB32(),
  'uid': d.uid,
};

Driver _driverFromMap(Map<String, dynamic> m) => Driver(
  name: _str(m['name']),
  contact: _str(m['contact']),
  role: _enum(DriverRole.values, m['role'], DriverRole.guest),
  color: Color(_int(m['color'], 0xFF3B82C4)),
  uid: m['uid'] is String ? m['uid'] as String : null,
);

Map<String, Object?> _scheduleToMap(StartSchedule s) => {
  'hour': s.time.hour,
  'minute': s.time.minute,
  'days': (s.days.toList()..sort()),
  'minutes': s.minutes,
  'enabled': s.enabled,
};

StartSchedule _scheduleFromMap(Map<String, dynamic> m) => StartSchedule(
  time: TimeOfDay(hour: _int(m['hour'], 7), minute: _int(m['minute'], 0)),
  days: {
    for (final d in (m['days'] as List? ?? const []))
      if (d is num && d >= 1 && d <= 7) d.toInt(),
  },
  minutes: _int(m['minutes'], 15),
  enabled: _bool(m['enabled'], true),
);

/// `users/{uid}`: profile, shared drivers, schedules and every setting.
Map<String, Object?> userToMap(AppState s) {
  final p = s.profile;
  return {
    'profileDone': s.profileDone,
    if (s.consentAt != null) 'consent': {'version': 1, 'at': s.consentAt},
    'profile': {
      'firstName': p.firstName,
      'lastName': p.lastName,
      'phone': p.phone,
      'email': p.email,
      'address': p.address,
      'city': p.city,
      'district': p.district,
      'zip': p.zip,
    },
    'drivers': [
      for (final d in s.drivers)
        if (!d.isMe) _driverToMap(d),
    ],
    'schedules': [for (final x in s.schedules) _scheduleToMap(x)],
    'home': {
      'order': [for (final x in s.sectionOrder) x.name],
      'hidden': [for (final x in s.hiddenSections) x.name],
    },
    'alerts': {
      'alarm': s.alarmAlert,
      'maintenance': s.maintenanceAlert,
      'serviceIntervalKm': s.serviceIntervalKm,
      'serviceDueDate': s.serviceDueDate,
      'lowBattery': s.lowBatteryAlert,
      'engine': s.engineAlert,
      'remoteStart': s.remoteStartAlert,
      'lowSim': s.lowSimAlert,
    },
    'system': {
      'runtimeMinutes': s.runtimeMinutes,
      'batteryProtection': s.batteryProtection,
      'startAttempts': s.startAttempts,
      'alarmSensitivity': s.alarmSensitivity,
      'sirenSound': s.sirenSound,
      'coldStart': s.coldStart,
      'coldStartThreshold': s.coldStartThreshold,
      'heaterInstalled': s.heaterInstalled,
      'serviceMode': s.serviceMode,
      'serviceModeUntil': s.serviceModeUntil,
    },
    'app': {
      'requireBiometrics': s.requireBiometrics,
      'commandConfirmation': s.commandConfirmation,
      'audibleConfirmation': s.audibleConfirmation,
      'vibrationConfirmation': s.vibrationConfirmation,
      'autoRefresh': s.autoRefresh,
      'metric': s.metric,
      'startGesture': s.startGesture.name,
    },
  };
}

Map<String, dynamic> _map(Object? x) =>
    x is Map ? Map<String, dynamic>.from(x) : const {};

/// Puts a saved `users/{uid}` record into [s]. Missing values keep what [s]
/// already has, so older records still load.
void applyUserMap(AppState s, Map<String, dynamic> m) {
  s.profileDone = _bool(m['profileDone'], false);
  final consent = _date(_map(m['consent'])['at']);
  if (consent != null) s.consentAt = consent;
  final p = _map(m['profile']), pr = s.profile;
  pr
    ..firstName = _str(p['firstName'], pr.firstName)
    ..lastName = _str(p['lastName'], pr.lastName)
    ..phone = _str(p['phone'], pr.phone)
    ..email = _str(p['email'], pr.email)
    ..address = _str(p['address'], pr.address)
    ..city = _str(p['city'], pr.city)
    ..district = _str(p['district'], pr.district)
    ..zip = _str(p['zip'], pr.zip);

  if (m['drivers'] is List) {
    s.drivers
      ..removeWhere((d) => !d.isMe)
      ..addAll([for (final d in m['drivers'] as List) _driverFromMap(_map(d))]);
  }
  if (m['schedules'] is List) {
    s.schedules
      ..clear()
      ..addAll([
        for (final x in m['schedules'] as List) _scheduleFromMap(_map(x)),
      ]);
  }

  final home = _map(m['home']);
  if (home['order'] is List) {
    final order = [
      for (final n in home['order'] as List)
        ?_enum<HomeSection?>(HomeSection.values, n, null),
    ];
    // Sections added in later app versions go at the end.
    s.sectionOrder = [
      ...order,
      ...HomeSection.values.where((x) => !order.contains(x)),
    ];
  }
  if (home['hidden'] is List) {
    s.hiddenSections = {
      for (final n in home['hidden'] as List)
        ?_enum<HomeSection?>(HomeSection.values, n, null),
    };
  }

  final a = _map(m['alerts']);
  s
    ..alarmAlert = _bool(a['alarm'], s.alarmAlert)
    ..maintenanceAlert = _bool(a['maintenance'], s.maintenanceAlert)
    ..serviceIntervalKm = _int(a['serviceIntervalKm'], s.serviceIntervalKm)
    ..serviceDueDate = _date(a['serviceDueDate']) ?? s.serviceDueDate
    ..lowBatteryAlert = _bool(a['lowBattery'], s.lowBatteryAlert)
    ..engineAlert = _bool(a['engine'], s.engineAlert)
    ..remoteStartAlert = _bool(a['remoteStart'], s.remoteStartAlert)
    ..lowSimAlert = _bool(a['lowSim'], s.lowSimAlert);

  final y = _map(m['system']);
  s
    ..runtimeMinutes = _int(y['runtimeMinutes'], s.runtimeMinutes)
    ..batteryProtection = _bool(y['batteryProtection'], s.batteryProtection)
    ..startAttempts = _int(y['startAttempts'], s.startAttempts)
    ..alarmSensitivity = _int(y['alarmSensitivity'], s.alarmSensitivity)
    ..sirenSound = _bool(y['sirenSound'], s.sirenSound)
    ..coldStart = _bool(y['coldStart'], s.coldStart)
    ..coldStartThreshold = _int(y['coldStartThreshold'], s.coldStartThreshold)
    ..heaterInstalled = _bool(y['heaterInstalled'], s.heaterInstalled)
    ..serviceMode = _bool(y['serviceMode'], s.serviceMode)
    ..serviceModeUntil = _date(y['serviceModeUntil']);

  final ap = _map(m['app']);
  s
    ..requireBiometrics = _bool(ap['requireBiometrics'], s.requireBiometrics)
    ..commandConfirmation = _bool(
      ap['commandConfirmation'],
      s.commandConfirmation,
    )
    ..audibleConfirmation = _bool(
      ap['audibleConfirmation'],
      s.audibleConfirmation,
    )
    ..vibrationConfirmation = _bool(
      ap['vibrationConfirmation'],
      s.vibrationConfirmation,
    )
    ..autoRefresh = _bool(ap['autoRefresh'], s.autoRefresh)
    ..metric = _bool(ap['metric'], s.metric)
    ..startGesture = _enum(
      StartGesture.values,
      ap['startGesture'],
      s.startGesture,
    );
}
