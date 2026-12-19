import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'auth/auth_service.dart';
import 'car_link/car_link.dart';
import 'data/cloud_sync.dart';
import 'data/photo_store.dart';
import 'data/pin_store.dart';
import 'data/store.dart';

// The sample data below is what a new user starts with. Once signed in, the
// user's own data is loaded from Firestore (see data/cloud_sync.dart).

class Vehicle {
  Vehicle({
    required this.id,
    required this.name,
    required this.year,
    required this.make,
    required this.model,
    required this.serial,
    required this.location,
    required this.address,
    required this.color,
    this.plate = '',
    this.vin = '',
    this.plan = 'Премиум',
    this.battery = 12.3,
    this.insideTemp = -8,
    this.outsideTemp = -18,
    this.engineTemp = -6,
    this.odometerKm = 64230,
    this.simBalance = 4800,
    this.deviceId,
    this.simNumber = '',
  });

  final String id;
  String name;
  String year;
  String make;
  String model;
  String serial;
  String plate;
  String vin;
  String plan;
  LatLng location;
  String address;
  Color color;

  /// User-picked car photo. Kept on this phone only (data/photo_store.dart).
  Uint8List? photo;

  /// ID of the installed car module (MQTT topic `asaalt/<id>/...`), or
  /// null for a car without one (demo data).
  String? deviceId;

  /// Phone number of the module's SIM card, for the SMS fallback.
  String simNumber;

  /// Someone else owns this car and shared it with the signed-in user.
  bool sharedWithMe = false;

  /// Who owns the car, and everyone with access (uid -> name), from the
  /// database. Empty in demo mode.
  String? ownerUid;
  Map<String, String> members = {};

  /// Command waiting for the car's reply, shown as "Илгээж байна…".
  CarCommand? sending;

  /// The car said `starting`: it is cranking and will answer `started` or
  /// `start_failed` (up to about a minute).
  bool starting = false;

  /// `status` said `stopping`: the car is switching off.
  bool stopping = false;

  /// Running with no countdown: started by hand (key / POWER button), or a
  /// stop failed. The module gives it no timer.
  bool get runsByHand => engineOn && engineEndsAt == null;

  /// Last GPS answer from the car module. [location] follows it; [fixAt]
  /// is when the GPS measured it, not when the app asked.
  CarFix? fix;
  DateTime? fixAt;

  /// The module answered `location,<ts>,none` and the app has no older fix.
  bool noGps = false;

  /// Real position from the module, rather than demo data.
  bool get hasFix => fix != null;

  bool engineOn = false;
  DateTime? engineStartedAt;
  DateTime? engineEndsAt;
  bool heaterOn = false;
  bool locked = true;
  bool doorsOpen = false;

  /// False while the real car hasn't reported its door wire (or has none):
  /// then nothing is shown about the doors. Demo cars always show theirs.
  bool doorsKnown = true;

  /// Car alarm on guard (PROTOCOL.md item 16). The module remembers it
  /// through a power cut.
  bool armed = false;

  /// False while the real car hasn't reported its alarm (older firmware
  /// sends nothing): then no alarm switch is shown.
  bool alarmKnown = true;

  /// Set while the alarm is going off: `door`, `engine`, `sensor`, or
  /// `unknown` when only `status` said `on`.
  String? alarmCause;

  bool get alarming => alarmCause != null;
  bool trunkOpen = false;
  bool hoodOpen = false;
  bool immobilizer = false;
  double battery;
  int insideTemp;
  int outsideTemp;
  int engineTemp;
  int odometerKm;
  int simBalance;
  String module = 'AS-1000 (ASL1000)';
  String firmware = 'AS1G2.01.MN';
  String signal = 'Сайн';
  DateTime updatedAt = DateTime.now();

  String get subtitle => '$year $make $model';

  bool get anythingOpen => doorsOpen || trunkOpen || hoodOpen;

  Duration get engineRemaining {
    final end = engineEndsAt;
    if (!engineOn || end == null) return Duration.zero;
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// 1.0 right after start, 0.0 when the run time is used up.
  double get engineFractionLeft {
    final start = engineStartedAt, end = engineEndsAt;
    if (!engineOn || start == null || end == null) return 0;
    final total = end.difference(start).inMilliseconds;
    return total <= 0
        ? 0
        : (engineRemaining.inMilliseconds / total).clamp(0.0, 1.0);
  }
}

enum DriverRole { owner, family, guest }

extension DriverRoleLabel on DriverRole {
  String get label => switch (this) {
    DriverRole.owner => 'Эзэмшигч',
    DriverRole.family => 'Гэр бүл',
    DriverRole.guest => 'Зочин (1 өдөр)',
  };
}

class Driver {
  Driver({
    required this.name,
    required this.contact,
    required this.role,
    required this.color,
    this.isMe = false,
    this.uid,
  });

  /// The account this driver signed in with, once the car is shared.
  String? uid;
  String name;
  String contact;
  DriverRole role;
  Color color;
  final bool isMe;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join().toUpperCase();
  }
}

enum EventType {
  report,
  start,
  stop,
  autoStop,
  safetyStop,
  doorsOpened,
  armed,
  disarmed,
  manualStart,
  manualStop,
  lock,
  unlock,
  alarm,
  lowBattery,
  siren,
  lights,
  heater,
}

extension EventTypeInfo on EventType {
  String get label => switch (this) {
    EventType.report => 'Төхөөрөмжийн тайлан',
    EventType.start => 'Алсаас асаасан',
    EventType.stop => 'Алсаас унтраасан',
    EventType.autoStop => 'Таймераар унтарсан',
    EventType.safetyStop => 'Өөрөө унтарсан',
    EventType.doorsOpened => 'Хаалга нээгдсэн',
    EventType.armed => 'Хамгаалалтад авсан',
    EventType.disarmed => 'Хамгаалалтаас гаргасан',
    EventType.manualStart => 'Түлхүүрээр асаасан',
    EventType.manualStop => 'Түлхүүрээр унтраасан',
    // The module can't see the doors: it only presses the remote's button.
    EventType.lock => 'Түгжих дохио өгсөн',
    EventType.unlock => 'Тайлах дохио өгсөн',
    EventType.alarm => 'Дохиолол ажилласан',
    EventType.lowBattery => 'Аккумулятор сул',
    EventType.siren => 'Дуут дохио өгсөн',
    EventType.lights => 'Гэрэл анивчуулсан',
    EventType.heater => 'Халаагч асаасан',
  };

  bool get isAlert =>
      this == EventType.alarm ||
      this == EventType.lowBattery ||
      this == EventType.doorsOpened ||
      this == EventType.safetyStop;

  bool get isCommand => !isAlert && this != EventType.report;
}

class ActivityEvent {
  ActivityEvent({
    required this.vehicle,
    required this.type,
    required this.time,
    required this.location,
    required this.address,
    this.by,
  });
  final Vehicle vehicle;
  final EventType type;
  final DateTime time;
  final LatLng location;
  final String address;
  final Driver? by;

  String get title => type.label;
  bool get isAlert => type.isAlert;
}

/// Weekly remote start, e.g. weekdays at 07:30 for 15 minutes.
class StartSchedule {
  StartSchedule({
    required this.time,
    required this.days,
    this.minutes = 15,
    this.enabled = true,
  });
  TimeOfDay time;
  Set<int> days; // DateTime.monday (1) .. DateTime.sunday (7)
  int minutes;
  bool enabled;
}

const weekdayShort = ['Да', 'Мя', 'Лх', 'Пү', 'Ба', 'Бя', 'Ня'];

String describeDays(Set<int> days) {
  if (days.length == 7) return 'Өдөр бүр';
  if (days.length == 5 && days.every((d) => d <= 5)) return 'Ажлын өдрүүд';
  if (days.length == 2 && days.containsAll({6, 7})) return 'Амралтын өдрүүд';
  final sorted = days.toList()..sort();
  return sorted.map((d) => weekdayShort[d - 1]).join(', ');
}

enum HomeSection {
  location,
  drivers,
  battery,
  temperature,
  schedule,
  status,
  driving,
  system,
}

extension HomeSectionLabel on HomeSection {
  String get label => switch (this) {
    HomeSection.location => 'БАЙРШИЛ',
    HomeSection.drivers => 'ЖОЛООЧИД',
    HomeSection.battery => 'АККУМУЛЯТОР',
    HomeSection.temperature => 'ТЕМПЕРАТУР',
    HomeSection.schedule => 'ХУВААРЬТ АСААЛТ',
    HomeSection.status => 'ТӨЛӨВ',
    HomeSection.driving => 'ГҮЙЛТ',
    HomeSection.system => 'СИСТЕМ',
  };
}

enum StartGesture { hold, slide }

class Profile {
  String firstName = 'Бат';
  String lastName = 'Болд';
  String phone = '+976 9911 2233';
  String email = 'bat.bold@example.mn';
  String address = 'Сөүлийн гудамж 12';
  String city = 'Улаанбаатар';
  String district = 'Сүхбаатар дүүрэг';
  String zip = '14200';
  String get fullName => '$firstName $lastName';
}

/// A phone number as `+97699112233`, or null if it isn't one. Eight digits
/// are taken as a Mongolian number.
String? normalizePhone(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 8) return '+976$digits';
  if (input.trim().startsWith('+') && digits.length >= 8) return '+$digits';
  if (digits.length == 11 && digits.startsWith('976')) return '+$digits';
  return null;
}

/// `+97699112233` as `+976 9911 2233`. Other numbers are left as they are.
String prettyPhone(String phone) {
  final m = RegExp(r'^\+976(\d{4})(\d{4})$').firstMatch(phone);
  return m == null ? phone : '+976 ${m[1]} ${m[2]}';
}

class AppState extends ChangeNotifier {
  AppState({CarLink? link, this.auth, this.store, this.photos, this.pins}) {
    _showSignedInPhone();
    auth?.addListener(_onAuthChanged);
    if (link != null) _attachLink(link);
    final me = Driver(
      name: profile.fullName,
      contact: profile.email,
      role: DriverRole.owner,
      color: const Color(0xFF3B82C4),
      isMe: true,
    );
    drivers.add(me);
    final now = DateTime.now();
    const sample = [
      EventType.report,
      EventType.start,
      EventType.autoStop,
      EventType.lowBattery,
      EventType.lock,
      EventType.unlock,
      EventType.report,
      EventType.siren,
      EventType.alarm,
      EventType.report,
    ];
    for (var i = 0; i < sample.length; i++) {
      final v = vehicles[i % 3 == 2 ? 1 : 0];
      events.add(
        ActivityEvent(
          vehicle: v,
          type: sample[i],
          time: now.subtract(Duration(minutes: 7 + i * 95)),
          location: v.location,
          address: v.address,
          by: sample[i].isCommand ? me : null,
        ),
      );
    }
    _loadPhotos();
    // Load the signed-in user's own data (needs the sample list above).
    _syncAccount();
  }

  void _watchCars() {
    final link = this.link;
    if (link == null) return;
    for (final v in vehicles) {
      if (v.deviceId == null) continue;
      link.watch(v.deviceId!);
      v.doorsKnown = false;
      v.alarmKnown = false;
    }
  }

  /// Links [v] to the car module [deviceId] (null unlinks it).
  void setDeviceId(Vehicle v, String? deviceId) {
    if (v.deviceId == deviceId) return;
    v.deviceId = deviceId;
    final link = this.link;
    if (link == null || deviceId == null) return;
    link.watch(deviceId);
    v.doorsKnown = false;
    v.alarmKnown = false;
    _requestStatus(v);
  }

  final profile = Profile();

  final List<Vehicle> vehicles = [
    Vehicle(
      id: 'v1',
      name: 'Миний машин',
      year: '2019',
      make: 'Toyota',
      model: 'Land Cruiser 200',
      serial: '10220000250',
      deviceId: '8831',
      plate: '1234 УБА',
      location: const LatLng(47.9186, 106.9177),
      address: 'Сүхбаатарын талбай\nСүхбаатар дүүрэг, Улаанбаатар',
      color: const Color(0xFF4A5A6A),
    ),
    Vehicle(
        id: 'v2',
        name: 'Хоёр дахь машин',
        year: '2013',
        make: 'Toyota',
        model: 'Prius',
        serial: '10220000311',
        plate: '5678 УНЕ',
        location: const LatLng(47.9077, 106.8832),
        address: 'Энхтайваны өргөн чөлөө\nБаянгол дүүрэг, Улаанбаатар',
        color: const Color(0xFF2F6FD6),
        battery: 11.9,
        insideTemp: -14,
        outsideTemp: -21,
        engineTemp: -15,
        odometerKm: 182400,
        simBalance: 650,
      )
      // Demo state so the open-trunk visuals can be seen.
      ..trunkOpen = true
      ..locked = false,
  ];

  // Mock phone location until GPS is wired up.
  LatLng phoneLocation = const LatLng(47.9215, 106.9110);

  int selectedIndex = 0;
  Vehicle get vehicle => vehicles[selectedIndex];

  final List<Driver> drivers = [];
  final List<ActivityEvent> events = [];

  final List<StartSchedule> schedules = [
    StartSchedule(
      time: const TimeOfDay(hour: 7, minute: 30),
      days: {1, 2, 3, 4, 5},
    ),
    StartSchedule(
      time: const TimeOfDay(hour: 17, minute: 45),
      days: {1, 2, 3, 4, 5},
      minutes: 10,
      enabled: false,
    ),
  ];

  List<HomeSection> sectionOrder = List.of(HomeSection.values);
  // The hero card already shows door/trunk/hood state, so the old list is
  // hidden by default.
  Set<HomeSection> hiddenSections = {HomeSection.status};
  List<HomeSection> get visibleSections =>
      sectionOrder.where((s) => !hiddenSections.contains(s)).toList();

  // Alerts
  bool alarmAlert = true;
  bool maintenanceAlert = true;
  int serviceIntervalKm = 5000;
  DateTime serviceDueDate = DateTime(2027, 1, 26);
  bool lowBatteryAlert = true;
  bool engineAlert = false;
  bool remoteStartAlert = false;
  bool lowSimAlert = true;

  // System settings
  int runtimeMinutes = 15;
  bool batteryProtection = true;
  int startAttempts = 2;
  int alarmSensitivity = 1; // 0 low, 1 medium, 2 high
  bool sirenSound = true;
  bool coldStart = false;
  int coldStartThreshold = -20;
  bool heaterInstalled = true;

  // Service mode
  bool serviceMode = false;
  DateTime? serviceModeUntil;
  bool get serviceModeActive =>
      serviceMode &&
      (serviceModeUntil == null || serviceModeUntil!.isAfter(DateTime.now()));

  // App settings
  bool requireBiometrics = false;
  bool commandConfirmation = false;
  bool audibleConfirmation = false;
  bool vibrationConfirmation = true;
  bool autoRefresh = false;
  bool metric = true;
  StartGesture startGesture = StartGesture.hold;

  final Map<String, Timer> _engineTimers = {};

  /// Connection to the real car module; null in demo mode.
  CarLink? link;

  /// True when [link] was made from the signed-in user's own broker login
  /// (so it goes away again on sign-out).
  bool _accountLink = false;

  ({String username, String password})? _accountLogin;

  /// The broker login in use (the account's own, or the one built in for
  /// desk testing); null without a connection. The alarm watcher uses it.
  ({String username, String password})? get brokerLogin =>
      _accountLogin ??
      (link != null && MqttConfig.password.isNotEmpty
          ? (username: MqttConfig.username, password: MqttConfig.password)
          : null);

  /// Makes a link from a broker login; [MqttCarLink] normally. Tests swap it.
  CarLink Function(String username, String password) makeLink = (u, p) =>
      createCarLinkWith(username: u, password: p);

  void _attachLink(CarLink l) {
    link = l;
    l.onReply = _onCarReply;
    l.addListener(_onLinkChanged);
    _watchCars();
  }

  void _detachLink() {
    final l = link;
    if (l == null) return;
    l.removeListener(_onLinkChanged);
    l.close();
    link = null;
  }

  /// No broker login built into the app (a release build): use the one the
  /// admin stored for this user in Firestore (private/{uid}).
  Future<void> _connectAccountLink(DataStore store, String uid) async {
    if (link != null) return;
    final login = await store.loadBrokerLogin(uid);
    if (login == null || link != null || auth?.uid != uid) return;
    _accountLink = true;
    _accountLogin = login;
    final l = makeLink(login.username, login.password);
    _attachLink(l);
    l.connect();
    notifyListeners();
  }

  /// Phone sign-in; null when Firebase isn't set up (no sign-in, demo mode).
  final AuthService? auth;

  /// The database; null in demo mode. Used only while someone is signed in.
  final DataStore? store;

  CloudSync? _sync;

  /// True while the signed-in user's data is loading.
  bool cloudLoading = false;

  /// Set when loading failed (e.g. no internet on the very first launch);
  /// the app then keeps working without saving.
  String? cloudError;

  /// Loads the signed-in user's data, or stops syncing after sign-out.
  Future<void> _syncAccount() async {
    final uid = auth?.uid;
    final store = this.store;
    if (_sync?.uid == uid) return;
    _sync?.flushNow();
    _sync?.dispose();
    _sync = null;
    if (_accountLink) {
      _accountLink = false;
      _accountLogin = null;
      _detachLink();
    }
    if (store != null && uid == null) {
      // Signed out: this phone's PIN belonged to that account.
      pinSet = null;
      unlocked = false;
      _pinFails = 0;
      await pins?.clear();
    }
    if (store == null || uid == null) return;
    final sync = _sync = CloudSync(store, uid, phone: auth?.phone);
    cloudLoading = true;
    cloudError = null;
    notifyListeners();
    try {
      await sync.start(this);
    } catch (e) {
      debugPrint('[cloud] load failed: $e');
      if (_sync == sync) {
        sync.dispose();
        _sync = null;
      }
      cloudError = 'Өгөгдлийг ачаалж чадсангүй';
    }
    try {
      await _connectAccountLink(store, uid);
    } catch (e) {
      debugPrint('[cloud] no broker login: $e');
    }
    await _loadPin();
    cloudLoading = false;
    notifyListeners();
  }

  /// The account's data is loaded (signed in with the database).
  bool get cloudReady => _sync?.ready ?? false;

  /// Tries loading the account again after [cloudError].
  Future<void> retryCloud() => _syncAccount();

  /// Links a new car by its module ID: asks the car for its status and adds
  /// the car only if it answers. Returns an error message, or null.
  Future<String?> linkCar(String name, String deviceId) async {
    final link = this.link;
    if (link == null) {
      return 'Таны бүртгэлд төхөөрөмжтэй холбогдох эрх алга. '
          'Админтай холбогдоно уу.';
    }
    if (vehicles.any((v) => v.deviceId == deviceId)) {
      return 'Энэ төхөөрөмж аль хэдийн холбогдсон байна';
    }
    // The broker connection may still be coming up.
    final until = DateTime.now().add(const Duration(seconds: 15));
    while (link.state != LinkState.connected &&
        DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (link.state != LinkState.connected) {
      return 'Сервертэй холбогдож чадсангүй. Интернэтээ шалгана уу.';
    }
    link.watch(deviceId);
    final r = await link.send(deviceId, CarCommand.status);
    if (!r.ok) {
      return switch (r.outcome) {
        CommandOutcome.carOffline =>
          'Машин сүлжээнд алга байна. Төхөөрөмж асаалттай эсэхийг шалгана уу.',
        CommandOutcome.notConnected =>
          'Сервертэй холбогдож чадсангүй. Интернэтээ шалгана уу.',
        _ =>
          'Машин хариу өгсөнгүй. ID зөв эсэх, танд энэ машины эрх '
              'байгаа эсэхийг шалгана уу.',
      };
    }
    final v = Vehicle(
      id: newVehicleId(),
      name: name,
      year: '',
      make: '',
      model: '',
      serial: '',
      location: phoneLocation,
      address: 'Байршил тодорхойгүй',
      color: const Color(0xFF4A5A6A),
    );
    vehicles.add(v);
    selectedIndex = vehicles.length - 1;
    setDeviceId(v, deviceId);
    notifyListeners();
    return null;
  }

  /// Puts the cars and history loaded from the database in place of the
  /// sample ones.
  void replaceCloudData(List<Vehicle> cars, List<ActivityEvent> history) {
    for (final t in _engineTimers.values) {
      t.cancel();
    }
    _engineTimers.clear();
    vehicles
      ..clear()
      ..addAll(cars);
    events
      ..clear()
      ..addAll(history);
    if (selectedIndex >= vehicles.length) selectedIndex = 0;
    _watchCars();
    _loadPhotos();
  }

  /// Car photos on this phone; null on the web and in tests.
  final PhotoStore? photos;

  /// The photo last saved (or loaded) per car, to save only changes.
  final _savedPhotos = <String, Uint8List?>{};

  Future<void> _loadPhotos() async {
    final photos = this.photos;
    if (photos == null) return;
    var found = false;
    for (final v in List.of(vehicles)) {
      if (_savedPhotos.containsKey(v.id)) continue;
      try {
        final bytes = await photos.load(v.id);
        _savedPhotos[v.id] = bytes;
        // A photo picked while this was loading wins.
        if (bytes != null && v.photo == null) {
          v.photo = bytes;
          found = true;
        }
      } catch (e) {
        debugPrint('[photos] load failed: $e');
      }
    }
    if (found) notifyListeners();
  }

  void _savePhotos() {
    final photos = this.photos;
    if (photos == null) return;
    for (final v in vehicles) {
      if (identical(v.photo, _savedPhotos[v.id])) continue;
      _savedPhotos[v.id] = v.photo;
      photos
          .save(v.id, v.photo)
          .catchError((Object e) => debugPrint('[photos] save failed: $e'));
    }
  }

  // ------------------------------------------------- registration and PIN

  /// The PIN for this phone; null in demo mode and tests that don't care.
  final PinStore? pins;

  /// A PIN is set on this phone (null while checking).
  bool? pinSet;

  /// The PIN was typed (or none is needed) since the app started.
  bool unlocked = false;
  int _pinFails = 0;

  /// The user filled in their profile (name...) after signing up.
  bool profileDone = false;

  /// When the user accepted the terms (welcome screen).
  DateTime? consentAt;

  /// New account: the sample name and email go away.
  void clearSampleProfile() {
    profile
      ..firstName = ''
      ..lastName = ''
      ..email = ''
      ..address = ''
      ..city = ''
      ..district = ''
      ..zip = '';
    profileDone = false;
    _showSignedInPhone();
  }

  void saveProfile({
    required String firstName,
    required String lastName,
    required String email,
  }) => update(() {
    profile
      ..firstName = firstName
      ..lastName = lastName
      ..email = email;
    profileDone = true;
    final me = drivers.where((d) => d.isMe).firstOrNull;
    me?.name = profile.fullName;
    me?.contact = profile.phone;
  });

  Future<void> _loadPin() async {
    final pins = this.pins;
    if (pins == null) {
      pinSet = true;
      unlocked = true;
      return;
    }
    pinSet = await pins.hasPin();
  }

  Future<void> setPin(String pin) async {
    await pins?.setPin(pin);
    pinSet = true;
    unlocked = true;
    notifyListeners();
  }

  /// Checks the PIN. Five wrong tries in a row sign the user out.
  Future<bool> unlock(String pin) async {
    final ok = await (pins?.check(pin) ?? Future.value(true));
    if (ok) {
      _pinFails = 0;
      unlocked = true;
      notifyListeners();
    } else if (++_pinFails >= 5) {
      _pinFails = 0;
      await auth?.signOut();
    }
    return ok;
  }

  // ------------------------------------------------------------- sharing

  /// Makes a 6-character invite code for [v], valid for 24 hours.
  Future<String?> createInvite(Vehicle v) async {
    final sync = _sync;
    if (sync == null || v.sharedWithMe) return null;
    sync.flushNow();
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O, 1/I
    final r = Random.secure();
    final code = [for (var i = 0; i < 6; i++) chars[r.nextInt(chars.length)]]
        .join();
    await sync.store.createInvite(code, {
      'vehicleId': v.id,
      'ownerUid': sync.uid,
      'carName': v.name,
      'createdAt': DateTime.now(),
      'expiresAt': DateTime.now().add(const Duration(hours: 24)),
    });
    return code;
  }

  /// Joins the car of invite [code]. Returns an error message, or null.
  Future<String?> joinWithCode(String code) async {
    final sync = _sync;
    if (sync == null) return 'Нэвтэрсэн байх шаардлагатай';
    code = code.trim().toUpperCase();
    final Map<String, dynamic>? inv;
    try {
      inv = await sync.store.loadInvite(code);
    } catch (_) {
      return 'Интернэт холболтоо шалгана уу';
    }
    if (inv == null) return 'Ийм урилгын код олдсонгүй';
    final at = inv['expiresAt'];
    final expires = at is DateTime
        ? at
        : (at as dynamic)?.toDate() as DateTime?;
    if (expires == null || expires.isBefore(DateTime.now())) {
      return 'Урилгын кодын хугацаа дууссан. Эзэмшигчээс шинэ код аваарай.';
    }
    if (inv['ownerUid'] == sync.uid) return 'Энэ таны өөрийн машин байна';
    final id = inv['vehicleId'] as String;
    if (vehicles.any((v) => v.id == id)) {
      return 'Та энэ машинд аль хэдийн нэгдсэн';
    }
    try {
      await sync.store.joinVehicle(id, sync.uid, profile.fullName.trim(), code);
    } catch (e) {
      debugPrint('[join] $e');
      return 'Нэгдэж чадсангүй. Код зөв эсэхийг шалгана уу.';
    }
    await reloadCloud();
    return null;
  }

  /// Reads who has access to each car again (someone may have joined).
  Future<void> refreshMembers() async {
    final sync = _sync;
    if (sync == null) return;
    try {
      for (final (id, m) in await sync.store.loadVehicles(sync.uid)) {
        final v = vehicles.where((v) => v.id == id).firstOrNull;
        if (v == null) continue;
        final names = m['memberNames'] is Map ? m['memberNames'] as Map : {};
        final uids = m['memberUids'] is List ? m['memberUids'] as List : [];
        v.members = {
          for (final u in uids)
            if (u is String) u: '${names[u] ?? ''}',
        };
      }
      notifyListeners();
    } catch (e) {
      debugPrint('[share] refresh: $e');
    }
  }

  /// The owner takes [uid]'s access to [v] away.
  Future<void> removeMember(Vehicle v, String uid) async {
    final sync = _sync;
    if (sync == null || v.sharedWithMe) return;
    await sync.store.setMember(v.id, uid, add: false);
    update(() => v.members.remove(uid));
  }

  /// A shared user gives a car back.
  Future<void> leaveCar(Vehicle v) async {
    final sync = _sync;
    if (sync == null || !v.sharedWithMe) return;
    await sync.store.setMember(v.id, sync.uid, add: false);
    await reloadCloud();
  }

  /// Loads the account again from the database (after joining or leaving).
  Future<void> reloadCloud() async {
    _sync?.flushNow();
    _sync?.dispose();
    _sync = null;
    if (_accountLink) {
      _accountLink = false;
      _accountLogin = null;
      _detachLink();
    }
    await _syncAccount();
  }

  /// True when sharing really gives another account access (signed in,
  /// with the database). Otherwise drivers are only a list.
  bool get canShare => _sync != null;

  /// Gives the account that signed in with [contact] (a phone number)
  /// access to every car the signed-in user owns. Returns that account's
  /// uid, or an error message to show.
  Future<({String? uid, String? error})> shareWith(
    String contact, {
    String name = '',
  }) async {
    final sync = _sync;
    if (sync == null) return (uid: null, error: null);
    final phone = normalizePhone(contact);
    if (phone == null) {
      return (uid: null, error: 'Утасны дугаараа зөв оруулна уу');
    }
    if (phone == auth?.phone) {
      return (uid: null, error: 'Энэ таны өөрийн дугаар байна');
    }
    final String? uid;
    try {
      uid = await sync.store.findUserByPhone(phone);
    } catch (_) {
      return (uid: null, error: 'Интернэт холболтоо шалгана уу');
    }
    if (uid == null) {
      return (
        uid: null,
        error:
            'Энэ дугаараар апп-д нэвтэрсэн хэрэглэгч алга. '
            'Тэр эхлээд нэг удаа нэвтэрч орох хэрэгтэй.',
      );
    }
    await _setMember(uid, add: true, name: name);
    return (uid: uid, error: null);
  }

  /// Takes [d]'s access away again.
  Future<void> unshare(Driver d) async {
    final uid = d.uid;
    if (uid == null || _sync == null) return;
    await _setMember(uid, add: false);
  }

  Future<void> _setMember(String uid, {required bool add, String? name}) async {
    final sync = _sync!;
    sync.flushNow(); // a new car must exist before it can be shared
    for (final v in vehicles) {
      if (v.sharedWithMe) continue;
      await sync.store
          .setMember(v.id, uid, add: add, name: name)
          .catchError((Object e) => debugPrint('[share] $e'));
      if (add) {
        v.members[uid] = name ?? '';
      } else {
        v.members.remove(uid);
      }
    }
  }

  /// Id for a car the user adds.
  String newVehicleId() =>
      store?.newId() ?? 'v${DateTime.now().millisecondsSinceEpoch}';

  /// Every change also goes to the database (when signed in).
  @override
  void notifyListeners() {
    super.notifyListeners();
    _sync?.changed();
    _savePhotos();
  }

  /// The signed-in number is the account, so it replaces the demo one.
  void _showSignedInPhone() {
    final phone = auth?.phone;
    if (phone != null) profile.phone = prettyPhone(phone);
  }

  void _onAuthChanged() {
    _showSignedInPhone();
    notifyListeners();
    _syncAccount();
  }

  /// True when [v]'s commands go to the real car instead of the mock.
  bool isLinked(Vehicle v) => link != null && v.deviceId != null;

  /// Car online per its last retained status; null while unknown.
  bool? isOnline(Vehicle v) => isLinked(v) ? link!.isOnline(v.deviceId!) : null;

  /// The app can't reach [v] over the internet right now: offer SMS instead.
  /// Signed in with the database: only real, connected cars can be used.
  /// (Demo mode, without sign-in, keeps the old behaviour.)
  bool get realCarsOnly => store != null && auth?.uid != null;

  /// Why [v] can't be controlled right now, or null if it can.
  String? controlBlockReason(Vehicle v) {
    if (!realCarsOnly) return null;
    final link = this.link;
    if (link == null) {
      return 'Таны бүртгэлд төхөөрөмжтэй холбогдох эрх алга. '
          'Админтай холбогдоно уу.';
    }
    if (v.deviceId == null) return 'Энэ машинд төхөөрөмж холбогдоогүй';
    if (link.state != LinkState.connected) {
      return 'Сервертэй холбогдож байна…';
    }
    if (isOnline(v) != true) return 'Машин сүлжээнд холбогдоогүй байна';
    return null;
  }

  bool canControl(Vehicle v) => controlBlockReason(v) == null;

  /// A real car (not demo data), even while it can't be reached.
  bool isRealCar(Vehicle v) =>
      isLinked(v) || (realCarsOnly && v.deviceId != null);

  bool needsSmsFallback(Vehicle v) {
    if (realCarsOnly && !canControl(v)) return true;
    if (!isLinked(v)) return false;
    final s = link!.state;
    return s == LinkState.failed ||
        s == LinkState.disconnected ||
        isOnline(v) == false;
  }

  /// Messages about a car that nobody on this phone asked for (it stopped by
  /// itself, battery low, a start by SMS failed). The shell shows them.
  final _notices = StreamController<CarNotice>.broadcast();
  Stream<CarNotice> get notices => _notices.stream;

  void _notice(String message, IconData icon) =>
      _notices.add(CarNotice(message, icon));

  /// `alarm,on`: the shell shows it as an urgent alert with Disarm.
  final _alarms = StreamController<Vehicle>.broadcast();
  Stream<Vehicle> get alarms => _alarms.stream;

  /// Sends a command to the real car and waits for its final reply. Engine
  /// state itself is updated from the replies in [_onCarReply].
  Future<CommandResult> sendToCar(
    Vehicle v,
    CarCommand command, {
    int? minutes,
  }) async {
    update(() => v.sending = command);
    try {
      return await link!.send(v.deviceId!, command, minutes: minutes);
    } finally {
      update(() {
        v.sending = null;
        v.starting = false;
        v.stopping = false;
      });
    }
  }

  LinkState? _linkState;

  /// Messages sent while the app was disconnected aren't repeated, so ask
  /// every car for its state after each (re)connect.
  void _onLinkChanged() {
    final s = link!.state;
    if (s == LinkState.connected && _linkState != LinkState.connected) {
      for (final v in vehicles.where(isLinked)) {
        _requestStatus(v);
      }
    }
    _linkState = s;
    notifyListeners();
  }

  final _statusAskedAt = <String, DateTime>{};

  /// Asks the car for engine, run time, battery and hood, then its position.
  /// A reconnect and the retained `online` right after it only ask once.
  Future<void> _requestStatus(Vehicle v) async {
    if (!isLinked(v)) return;
    final last = _statusAskedAt[v.id];
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 5)) {
      return;
    }
    _statusAskedAt[v.id] = DateTime.now();
    await link!.send(v.deviceId!, CarCommand.status);
    await locate(v);
  }

  /// Asks the car module where it is. The answer lands in [Vehicle.fix]
  /// through [_onCarReply].
  Future<CommandResult> locate(Vehicle v) async {
    if (!isLinked(v)) return const CommandResult(CommandOutcome.notConnected);
    return link!.send(v.deviceId!, CarCommand.locate);
  }

  void _applyFix(Vehicle v, CarReply reply) {
    if (CarFix.isNone(reply)) {
      // Keep showing an older fix as the last known position.
      v.noGps = v.fix == null;
      return;
    }
    final f = CarFix.from(reply);
    if (f == null) return;
    v
      ..fix = f
      ..fixAt = DateTime.now().subtract(f.age)
      ..noGps = false
      ..location = LatLng(f.lat, f.lon)
      ..address = '${f.lat.toStringAsFixed(5)}, ${f.lon.toStringAsFixed(5)}';
  }

  void _onCarReply(String carId, CarReply reply) {
    final v = vehicles.where((v) => v.deviceId == carId).firstOrNull;
    if (v == null) return;
    // Also covers another phone, the SMS fallback (`started,sms`) and bench
    // tests (`local`). Only a reply to this phone's own command is "by me".
    final byMe = v.sending != null && reply.ts != null;
    switch (reply.word) {
      case 'online':
        update(() => v.updatedAt = DateTime.now());
        _requestStatus(v);
      case 'offline':
        update(() => v.updatedAt = DateTime.now());
      case 'starting':
        update(() => v.starting = true);
      case 'started':
        update(() => v.starting = false);
        final minutes = reply.minutes ?? runtimeMinutes;
        if (v.engineOn) {
          // A start while running only sets a new run time.
          update(() => _setRunTime(v, minutes));
        } else {
          startEngine(v, byMe: byMe, minutes: minutes);
        }
      case 'refused' || 'start_failed':
        update(() {
          v.starting = false;
          if (reply.reason == 'hood_open') v.hoodOpen = true;
          if (reply.reason == 'engine_on') {
            // Someone is already running it with the key.
            _markRunningByHand(v);
          } else if (reply.word == 'start_failed') {
            _markOff(v);
          }
        });
        // My own command's answer is shown by whoever sent it.
        if (!byMe) {
          _notice(
            '${v.name}: ${startProblem(reply.word, reply.reason)}',
            Icons.block,
          );
        }
      case 'stopped':
        update(() => v.starting = false);
        if (!v.engineOn) return;
        final why = reply.stopReason;
        if (why == null) {
          stopEngine(v, byMe: byMe);
          return;
        }
        update(() {
          if (why == StopReason.hood) v.hoodOpen = true;
          _stop(
            v,
            type: why == StopReason.timer
                ? EventType.autoStop
                : EventType.safetyStop,
          );
        });
        _notice('${v.name}: ${stopReasonText(why)}', switch (why) {
          StopReason.timer => Icons.timer_off_outlined,
          _ => Icons.gpp_maybe_outlined,
        });
      case 'status':
        final s = CarStatus.from(reply);
        if (s != null) update(() => _applyStatus(v, s));
      case 'stop_failed':
        // It is still running, whatever the app thought.
        update(() => _markRunningByHand(v));
        // My own stop's answer is shown by whoever sent it.
        if (!byMe) {
          _notice('${v.name}: $stopFailedText', Icons.warning_amber_rounded);
        }
      case 'engine':
        // Started / switched off by hand, not by the module.
        final on = reply.ref == 'on';
        if (reply.ref != 'on' && reply.ref != 'off') return;
        final changed = v.engineOn != on;
        update(() {
          if (on) {
            _markRunningByHand(v);
          } else {
            _markOff(v);
          }
          if (changed) {
            _log(
              v,
              on ? EventType.manualStart : EventType.manualStop,
              byMe: false,
            );
          }
        });
        if (changed && engineAlert) {
          _notice(
            on
                ? '${v.name}: түлхүүрээр асаалаа'
                : '${v.name}: хөдөлгүүр унтарлаа',
            on ? Icons.key_outlined : Icons.power_off_outlined,
          );
        }
      case 'doors':
        if (reply.ref != 'open' && reply.ref != 'closed') return;
        final open = reply.ref == 'open';
        final opened = open && !(v.doorsKnown && v.doorsOpen);
        update(() {
          v.doorsKnown = true;
          v.doorsOpen = open;
          // While parked a door opening is worth keeping; while driving
          // it is just people getting in and out.
          if (opened && !v.engineOn) {
            _log(v, EventType.doorsOpened, byMe: false);
          }
        });
        if (opened && !v.engineOn && !v.armed && alarmAlert) {
          _notice('${v.name}: хаалга нээгдлээ', Icons.sensor_door_outlined);
        }
      case 'armed' || 'disarmed':
        final arm = reply.word == 'armed';
        final changed = !v.alarmKnown || v.armed != arm;
        update(() {
          v.alarmKnown = true;
          v.armed = arm;
          if (!arm) v.alarmCause = null;
          // "Also sent if it already was": log real changes only.
          if (changed) {
            _log(v, arm ? EventType.armed : EventType.disarmed, byMe: byMe);
          }
        });
      case 'alarm':
        if (reply.ref == 'off') {
          update(() => v.alarmCause = null);
          return;
        }
        if (reply.ref != 'on') return;
        final wasGoing = v.alarming;
        update(() {
          v.alarmKnown = true;
          v.armed = true;
          v.alarmCause = reply.reason ?? 'unknown';
          if (!wasGoing) _log(v, EventType.alarm, byMe: false);
        });
        if (!wasGoing && alarmAlert) _alarms.add(v);
      case 'siren':
        update(() => _log(v, EventType.siren, byMe: byMe));
      case 'locked' || 'unlocked':
        update(() {
          v.locked = reply.word == 'locked';
          _log(v, v.locked ? EventType.lock : EventType.unlock, byMe: byMe);
        });
      case 'location':
        update(() => _applyFix(v, reply));
      case 'battery_low':
        update(() {
          v.battery = reply.volts ?? v.battery;
          _log(v, EventType.lowBattery, byMe: false);
        });
        if (lowBatteryAlert) {
          _notice(
            '${v.name}: аккумулятор сул байна'
            '${reply.volts == null ? '' : ' · ${reply.volts!.toStringAsFixed(1)} V'}',
            Icons.battery_alert_outlined,
          );
        }
    }
  }

  /// Syncs [v] with the car's own view without logging events.
  void _applyStatus(Vehicle v, CarStatus s) {
    v.updatedAt = DateTime.now();
    if (s.hoodOpen != null) v.hoodOpen = s.hoodOpen!;
    v.doorsKnown = s.doorsOpen != null;
    v.doorsOpen = s.doorsOpen ?? false;
    v.alarmKnown = s.alarm != null;
    v.armed = s.alarm == 'armed' || s.alarm == 'on';
    if (s.alarm == 'on') {
      // Status doesn't say why; keep the cause if alarm,on told us.
      v.alarmCause ??= 'unknown';
    } else {
      v.alarmCause = null;
    }
    if (s.volts != null) v.battery = s.volts!;
    v.starting = s.engine == 'starting';
    v.stopping = s.engine == 'stopping';
    switch (s.engine) {
      case 'running':
        v.engineOn = true;
        _setRunTime(v, s.minutesLeft);
      case 'manual':
        _markRunningByHand(v);
      case 'off':
        _markOff(v);
    }
  }

  /// The one engine flag (PROTOCOL.md "Is the engine on?"): running, but
  /// with no countdown.
  void _markRunningByHand(Vehicle v) {
    _engineTimers.remove(v.id)?.cancel();
    v.engineOn = true;
    v.engineStartedAt = null;
    v.engineEndsAt = null;
  }

  void _markOff(Vehicle v) {
    _engineTimers.remove(v.id)?.cancel();
    v.engineOn = false;
    v.engineStartedAt = null;
    v.engineEndsAt = null;
    v.heaterOn = false;
  }

  void _setRunTime(Vehicle v, int minutes) {
    v.engineStartedAt = DateTime.now();
    v.engineEndsAt = DateTime.now().add(Duration(minutes: minutes));
    _armTimer(v);
  }

  void update(VoidCallback fn) {
    fn();
    notifyListeners();
  }

  void selectVehicle(int i) => update(() => selectedIndex = i);

  void _log(Vehicle v, EventType type, {bool byMe = true}) {
    v.updatedAt = DateTime.now();
    final event = ActivityEvent(
      vehicle: v,
      type: type,
      time: DateTime.now(),
      location: v.location,
      address: v.address,
      by: byMe && type.isCommand && type != EventType.autoStop
          ? drivers.first
          : null,
    );
    events.insert(0, event);
    _sync?.logged(event);
  }

  /// Why a remote start is not allowed right now, or null if it is.
  String? startBlockReason(Vehicle v) {
    if (serviceModeActive) return 'Засварын горимд алсын асаалт хаалттай';
    if (v.immobilizer) return 'Хөдөлгүүр хориглогдсон байна';
    if (v.hoodOpen) return 'Капот онгорхой байна';
    if (batteryProtection && v.battery < 11.8) {
      return 'Аккумулятор сул тул асаах боломжгүй';
    }
    return null;
  }

  void startEngine(Vehicle v, {bool byMe = true, int? minutes}) => update(() {
    v.engineOn = true;
    _setRunTime(v, minutes ?? runtimeMinutes);
    _log(v, EventType.start, byMe: byMe);
  });

  void stopEngine(Vehicle v, {bool byMe = true}) =>
      update(() => _stop(v, type: EventType.stop, byMe: byMe));

  void extendEngine(Vehicle v, {int minutes = 5}) => update(() {
    if (!v.engineOn) return;
    v.engineEndsAt = (v.engineEndsAt ?? DateTime.now()).add(
      Duration(minutes: minutes),
    );
    _armTimer(v);
  });

  void _stop(Vehicle v, {required EventType type, bool byMe = true}) {
    _engineTimers.remove(v.id)?.cancel();
    if (!v.engineOn) return;
    v.engineOn = false;
    v.engineStartedAt = null;
    v.engineEndsAt = null;
    v.heaterOn = false;
    _log(v, type, byMe: byMe);
  }

  void _armTimer(Vehicle v) {
    _engineTimers.remove(v.id)?.cancel();
    if (!isLinked(v)) {
      _engineTimers[v.id] = Timer(
        v.engineRemaining,
        () => update(() => _stop(v, type: EventType.autoStop)),
      );
      return;
    }
    // The car runs its own timer and says `stopped,timer`. If that message
    // got lost, ask a little after the countdown ends.
    _engineTimers[v.id] = Timer(
      v.engineRemaining + const Duration(seconds: 10),
      () async {
        if (!v.engineOn) return;
        final r = await link!.send(v.deviceId!, CarCommand.status);
        // Can't reach the car, but it will have stopped on its own.
        if (!r.ok && v.engineOn) {
          update(() => _stop(v, type: EventType.autoStop));
        }
      },
    );
  }

  void setLocked(Vehicle v, bool locked) => update(() {
    v.locked = locked;
    _log(v, locked ? EventType.lock : EventType.unlock);
  });

  /// Demo cars only; a real car is armed through [sendToCar].
  void setArmed(Vehicle v, bool arm) => update(() {
    v.armed = arm;
    if (!arm) v.alarmCause = null;
    _log(v, arm ? EventType.armed : EventType.disarmed);
  });

  void siren(Vehicle v) => update(() => _log(v, EventType.siren));

  void flashLights(Vehicle v) => update(() => _log(v, EventType.lights));

  void toggleHeater(Vehicle v) => update(() {
    v.heaterOn = !v.heaterOn;
    if (v.heaterOn) _log(v, EventType.heater);
  });

  void refresh() => update(() {
    for (final v in vehicles) {
      v.updatedAt = DateTime.now();
    }
  });

  @override
  void dispose() {
    for (final t in _engineTimers.values) {
      t.cancel();
    }
    auth?.removeListener(_onAuthChanged);
    _sync?.flushNow();
    _sync?.dispose();
    _detachLink();
    _notices.close();
    _alarms.close();
    super.dispose();
  }

  // Display helpers that respect the units setting.
  String temp(int celsius) =>
      metric ? '$celsius°C' : '${(celsius * 9 / 5 + 32).round()}°F';
  String distanceValue(int km) =>
      thousands(metric ? km : (km * 0.621371).round());
  String get distanceUnit => metric ? 'км' : 'миль';
  String distance(double meters) {
    final km = meters / 1000;
    final v = metric ? km : km * 0.621371;
    return v < 1 && metric
        ? '${meters.round()} м'
        : '${v.toStringAsFixed(1)} $distanceUnit';
  }
}

/// A message from a car for whatever screen is showing.
class CarNotice {
  const CarNotice(this.message, this.icon);
  final String message;
  final IconData icon;
}

/// Why the car didn't start: `refused,<ts>,<reason>` /
/// `start_failed,<ts>,<reason>`.
String startProblem(String word, String? reason) => switch ((word, reason)) {
  ('refused', 'hood_open') => 'Капот онгорхой тул асаагаагүй',
  ('refused', 'brake_on') =>
    'Тоормос дарагдсан тул асаагаагүй. Машинд хүн байна уу?',
  ('refused', 'engine_on') =>
    'Машин түлхүүрээр асаалттай байна. Жолоодож байна уу?',
  ('refused', 'battery_low') => 'Аккумулятор сул тул асаагаагүй',
  ('refused', 'locked') =>
    '2 удаа асаж чадаагүй тул 30 минут алсын асаалт хаалттай',
  ('start_failed', 'no_start') => '3 удаа оролдсон ч асаагүй',
  ('start_failed', 'hood_open') => 'Асааж байхад капот нээгдсэн',
  ('start_failed', 'brake_on') => 'Асааж байхад тоормос дарагдсан',
  ('start_failed', _) => 'Машин асаж чадсангүй',
  _ => 'Машин асаахаас татгалзлаа',
};

/// `stop_failed`: the car pressed POWER 3 times and it still runs.
const stopFailedText =
    'машиныг унтрааж чадсангүй, асаалттай хэвээр байна. Машинаа шалгана уу';

/// What set the alarm off (`alarm,on,<cause>`).
String alarmCauseText(String? cause) => switch (cause) {
  'door' => 'хаалга нээгдсэн',
  'engine' => 'түлхүүрээр асаасан',
  'sensor' => 'дохиоллын мэдрэгч ажилласан',
  _ => 'дохиолол ажиллаж байна',
};

String stopReasonText(StopReason r) => switch (r) {
  StopReason.timer => 'хугацаа дуусч унтарлаа',
  StopReason.brake => 'тоормос дарагдсан тул унтарлаа. Машинд хүн байна уу?',
  StopReason.hood => 'капот нээгдсэн тул унтарлаа',
  StopReason.stalled => 'хөдөлгүүр өөрөө унтарчихлаа',
};

/// "Дөнгөж сая" / "5 мин өмнө" / "3 цагийн өмнө" for a GPS fix.
String fixAgeText(Duration age) {
  if (age.inSeconds < 60) return 'Дөнгөж сая шинэчлэгдсэн';
  if (age.inMinutes < 60) return 'Сүүлд ${age.inMinutes} мин өмнө харагдсан';
  if (age.inHours < 48) return 'Сүүлд ${age.inHours} цагийн өмнө харагдсан';
  return 'Сүүлд ${age.inDays} өдрийн өмнө харагдсан';
}

String thousands(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String two(int n) => n.toString().padLeft(2, '0');

String formatStamp(DateTime t) =>
    '${two(t.hour)}:${two(t.minute)} | ${t.year}.${two(t.month)}.${two(t.day)}';

String formatDate(DateTime t) => '${t.year} оны ${t.month} сарын ${t.day}';

String formatTimeOfDay(TimeOfDay t) => '${two(t.hour)}:${two(t.minute)}';

String formatCountdown(Duration d) =>
    '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
