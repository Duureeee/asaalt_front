// Where the app keeps its data between launches.
//
// Firestore layout (rules in firestore.rules):
//   users/{uid}                  profile, drivers, schedules, settings
//   vehicles/{vehicleId}         car details + ownerUid + memberUids
//   vehicles/{vehicleId}/events  history: started, alarm, doors…
//   invites/{code}               invite code for a car (vehicleId, expiresAt)
//   phones/{+976…}               uid of the account with that phone number,
//                                so an owner can share a car by number
//
// Like CarLink, the app only sees the DataStore interface, so tests and demo
// mode work without Firebase (MemoryStore).

import 'package:cloud_firestore/cloud_firestore.dart';

typedef Doc = Map<String, dynamic>;

abstract class DataStore {
  /// A new unique id for a vehicle record.
  String newId();

  /// `users/{uid}`, or null when this user has never saved anything.
  Future<Doc?> loadUser(String uid);

  /// Every vehicle [uid] owns or was shared, as (id, record) pairs.
  Future<List<(String, Doc)>> loadVehicles(String uid);

  /// The newest [limit] events of a vehicle, newest first.
  Future<List<Doc>> loadEvents(String vehicleId, {int limit = 50});

  // Writes are not awaited by the app: Firestore applies them to its local
  // copy at once and sends them when there is a connection.
  Future<void> saveUser(String uid, Doc data);
  Future<void> saveVehicle(String id, Doc data);
  Future<void> addEvent(String vehicleId, Doc data);

  /// Records that [phone] (E.164, e.g. +97699112233) belongs to [uid].
  Future<void> registerPhone(String phone, String uid);

  /// The account that signed in with [phone], or null if none has.
  Future<String?> findUserByPhone(String phone);

  /// Gives [uid] access to the car (shown as [name]), or takes it away.
  /// Also how a member leaves a car (their own uid, add: false).
  Future<void> setMember(
    String vehicleId,
    String uid, {
    required bool add,
    String? name,
  });

  /// Saves an invite code for a car.
  Future<void> createInvite(String code, Doc data);

  /// The invite with [code], or null.
  Future<Doc?> loadInvite(String code);

  /// Adds [uid] to the car the invite [code] is for.
  Future<void> joinVehicle(
    String vehicleId,
    String uid,
    String name,
    String code,
  );

  /// Removes a car record (only its owner may).
  Future<void> deleteVehicle(String id);

  /// The user's own broker login, stored by the admin in private/{uid}
  /// (fields mqttUsername, mqttPassword). Null if there is none.
  Future<({String username, String password})?> loadBrokerLogin(String uid);
}

({String username, String password})? _login(Doc? m) {
  final u = m?['mqttUsername'], p = m?['mqttPassword'];
  if (u is! String || p is! String || u.isEmpty || p.isEmpty) return null;
  return (username: u, password: p);
}

class FirestoreStore implements DataStore {
  FirestoreStore([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Doc> get _vehicles => _db.collection('vehicles');

  @override
  String newId() => _vehicles.doc().id;

  @override
  Future<Doc?> loadUser(String uid) async =>
      (await _db.collection('users').doc(uid).get()).data();

  @override
  Future<List<(String, Doc)>> loadVehicles(String uid) async {
    final q = await _vehicles.where('memberUids', arrayContains: uid).get();
    return [for (final d in q.docs) (d.id, d.data())];
  }

  @override
  Future<List<Doc>> loadEvents(String vehicleId, {int limit = 50}) async {
    final q = await _vehicles
        .doc(vehicleId)
        .collection('events')
        .orderBy('time', descending: true)
        .limit(limit)
        .get();
    return [for (final d in q.docs) d.data()];
  }

  @override
  Future<void> saveUser(String uid, Doc data) => _db
      .collection('users')
      .doc(uid)
      .set({...data, 'updatedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> saveVehicle(String id, Doc data) => _vehicles.doc(id).set({
    ...data,
    'updatedAt': FieldValue.serverTimestamp(),
  }, SetOptions(merge: true));

  @override
  Future<void> addEvent(String vehicleId, Doc data) =>
      _vehicles.doc(vehicleId).collection('events').add(data);

  @override
  Future<void> registerPhone(String phone, String uid) =>
      _db.collection('phones').doc(phone).set({'uid': uid});

  @override
  Future<String?> findUserByPhone(String phone) async {
    final d = await _db.collection('phones').doc(phone).get();
    final uid = d.data()?['uid'];
    return uid is String ? uid : null;
  }

  @override
  Future<({String username, String password})?> loadBrokerLogin(
    String uid,
  ) async => _login((await _db.collection('private').doc(uid).get()).data());

  @override
  Future<void> deleteVehicle(String id) => _vehicles.doc(id).delete();

  @override
  Future<void> setMember(
    String vehicleId,
    String uid, {
    required bool add,
    String? name,
  }) => _vehicles.doc(vehicleId).update({
    'memberUids': add
        ? FieldValue.arrayUnion([uid])
        : FieldValue.arrayRemove([uid]),
    'memberNames.$uid': add ? (name ?? '') : FieldValue.delete(),
  });

  @override
  Future<void> createInvite(String code, Doc data) =>
      _db.collection('invites').doc(code).set(data);

  @override
  Future<Doc?> loadInvite(String code) async =>
      (await _db.collection('invites').doc(code).get()).data();

  @override
  Future<void> joinVehicle(
    String vehicleId,
    String uid,
    String name,
    String code,
  ) => _vehicles.doc(vehicleId).update({
    'memberUids': FieldValue.arrayUnion([uid]),
    'memberNames.$uid': name,
    'joinCode': code,
  });
}

/// Keeps everything in memory. For tests.
class MemoryStore implements DataStore {
  final users = <String, Doc>{};
  final vehicles = <String, Doc>{};
  final events = <String, List<Doc>>{};
  int _next = 0;

  /// Counts writes, so tests can check nothing is saved twice.
  int writes = 0;

  @override
  String newId() => 'car${++_next}';

  @override
  Future<Doc?> loadUser(String uid) async => users[uid];

  @override
  Future<List<(String, Doc)>> loadVehicles(String uid) async => [
    for (final e in vehicles.entries)
      if ((e.value['memberUids'] as List).contains(uid)) (e.key, e.value),
  ];

  @override
  Future<List<Doc>> loadEvents(String vehicleId, {int limit = 50}) async {
    final list = [
      ...?events[vehicleId],
    ]..sort((a, b) => (b['time'] as DateTime).compareTo(a['time'] as DateTime));
    return list.take(limit).toList();
  }

  @override
  Future<void> saveUser(String uid, Doc data) async {
    writes++;
    users[uid] = data;
  }

  @override
  Future<void> saveVehicle(String id, Doc data) async {
    writes++;
    vehicles[id] = {...?vehicles[id], ...data};
  }

  @override
  Future<void> addEvent(String vehicleId, Doc data) async {
    writes++;
    (events[vehicleId] ??= []).add(data);
  }

  final phones = <String, String>{};
  final private = <String, Doc>{};

  @override
  Future<void> deleteVehicle(String id) async {
    writes++;
    vehicles.remove(id);
  }

  @override
  Future<({String username, String password})?> loadBrokerLogin(
    String uid,
  ) async => _login(private[uid]);

  @override
  Future<void> registerPhone(String phone, String uid) async =>
      phones[phone] = uid;

  @override
  Future<String?> findUserByPhone(String phone) async => phones[phone];

  @override
  Future<void> setMember(
    String vehicleId,
    String uid, {
    required bool add,
    String? name,
  }) async {
    writes++;
    final car = vehicles[vehicleId]!;
    final list = [...(car['memberUids'] as List)]..remove(uid);
    final names = Map<String, dynamic>.from(car['memberNames'] as Map? ?? {})
      ..remove(uid);
    if (add) {
      list.add(uid);
      names[uid] = name ?? '';
    }
    car['memberUids'] = list;
    car['memberNames'] = names;
  }

  final invites = <String, Doc>{};

  @override
  Future<void> createInvite(String code, Doc data) async =>
      invites[code] = data;

  @override
  Future<Doc?> loadInvite(String code) async => invites[code];

  @override
  Future<void> joinVehicle(
    String vehicleId,
    String uid,
    String name,
    String code,
  ) => setMember(vehicleId, uid, add: true, name: name);
}
