import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  static final _db = FirebaseFirestore.instance;

  static Future<void> saveUserProfile(
    String uid,
    Map<String, dynamic> data,
  ) async {
    await _db.collection('users').doc(uid).set(data, SetOptions(merge: true));
  }

  static Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data();
  }

  static Future<void> updateUserProfile(
    String uid,
    Map<String, dynamic> data,
  ) async {
    await _db.collection('users').doc(uid).update(data);
  }

  static Future<void> saveWorkoutLog(
    String uid,
    Map<String, dynamic> log,
  ) async {
    await _db.collection('users').doc(uid).collection('workouts').add(log);
  }

  static Future<void> saveMealLog(String uid, Map<String, dynamic> meal) async {
    await _db.collection('users').doc(uid).collection('meals').add(meal);
  }

  static Future<void> saveInsight(
    String uid,
    Map<String, dynamic> insight,
  ) async {
    await _db.collection('users').doc(uid).collection('insights').add(insight);
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> getWorkoutLogs(
    String uid,
  ) {
    return _db.collection('users').doc(uid).collection('workouts').snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> getMealLogs(String uid) {
    return _db.collection('users').doc(uid).collection('meals').snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> getInsights(String uid) {
    return _db.collection('users').doc(uid).collection('insights').snapshots();
  }
}
