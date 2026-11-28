import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/app_failure.dart';
import '../../lap/data/lap_repository.dart';
import '../../lap/domain/lap_state.dart';
import '../domain/weekly_report.dart';

/// Reads a week of laps straight from their deterministic document ids.
///
/// `laps/{childId}_{dateKey}` means no query at all: seven `get`s by id, no
/// composite index, and a missing day costs one empty read rather than a scan.
class WeeklyReportRepository {
  WeeklyReportRepository(this._db);

  final FirebaseFirestore _db;

  Future<WeeklyReport> load({
    required String childId,
    required List<String> dateKeys,
  }) async {
    try {
      final List<DocumentSnapshot<Map<String, dynamic>>> docs =
          await Future.wait(<Future<DocumentSnapshot<Map<String, dynamic>>>>[
        for (final String dateKey in dateKeys)
          _db.collection('laps').doc(LapRepository.lapDocId(childId, dateKey)).get(),
      ]);

      final Map<String, LapState?> laps = <String, LapState?>{};
      for (int i = 0; i < dateKeys.length; i++) {
        final DocumentSnapshot<Map<String, dynamic>> doc = docs[i];
        final Map<String, dynamic>? data = doc.data();
        laps[dateKeys[i]] = data == null ? null : LapState.fromMap(data);
      }
      return WeeklyReport.fromLaps(dateKeys: dateKeys, laps: laps);
    } on FirebaseException catch (error) {
      throw AppFailure.fromFirestore(error);
    }
  }
}
