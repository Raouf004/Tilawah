import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class StatsService {
  final _db = FirebaseFirestore.instance;
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  Future<Map<String, dynamic>> getMonthStats() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);

    final snap = await _db
        .collection('listening_sessions')
        .doc(_uid)
        .collection('sessions')
        .where('date', isGreaterThanOrEqualTo: start.toIso8601String())
        .where('date', isLessThan: end.toIso8601String())
        .get();

    final Map<int, int> perDay = {};
    final Map<String, int> perTrack = {};
    int totalSeconds = 0;

    for (final doc in snap.docs) {
      final d = doc.data();
      final day = DateTime.parse(d['date']).day;
      final secs = (d['durationSeconds'] as int);
      perDay[day] = (perDay[day] ?? 0) + secs;
      perTrack[d['trackId']] = (perTrack[d['trackId']] ?? 0) + secs;
      totalSeconds += secs;
    }

    final sortedTracks = perTrack.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return {
      'totalSeconds': totalSeconds,
      'perDay': perDay,
      'topTracks': sortedTracks.take(5).toList(),
    };
  }

  Future<void> saveSession(String trackId, int durationSeconds) async {
    await _db
        .collection('listening_sessions')
        .doc(_uid)
        .collection('sessions')
        .add({
          'trackId': trackId,
          'durationSeconds': durationSeconds,
          'date': DateTime.now().toIso8601String(),
        });
  }
}
