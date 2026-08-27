import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:microfintech/data/models/waste_challenge_model.dart';

class GamificationService {
  static final GamificationService _instance = GamificationService._internal();
  factory GamificationService() => _instance;
  GamificationService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _challengesRef(String tenantId) =>
      _db.collection('tenants').doc(tenantId).collection('waste_challenges');

  // Create a new challenge
  Future<void> createChallenge(String tenantId, WasteChallengeModel challenge) async {
    await _challengesRef(tenantId).add(challenge.toMap());
  }

  // Get active challenges stream
  Stream<List<WasteChallengeModel>> getChallengesStream(String tenantId) {
    return _challengesRef(tenantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => WasteChallengeModel.fromMap(doc.id, doc.data()))
            .toList());
  }

  // Update challenge progress
  Future<void> updateChallengeProgress(String tenantId, String challengeId, double newProgress) async {
    await _challengesRef(tenantId).doc(challengeId).update({
      'currentKg': newProgress,
      'status': FieldValue.serverTimestamp(), // Just to trigger listener
    });
  }

  // Recalculate progress based on actual transactions
  Future<void> syncChallengeProgress(String tenantId, WasteChallengeModel challenge) async {
    // Gunakan awal hari untuk startDate agar lebih inklusif
    final start = DateTime(challenge.startDate.year, challenge.startDate.month, challenge.startDate.day, 0, 0, 0);
    
    final transactions = await _db
        .collection('tenants')
        .doc(tenantId)
        .collection('waste_transactions')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
        .where('createdAt', isLessThanOrEqualTo: Timestamp.fromDate(challenge.endDate))
        .get();

    print('DEBUG_GAMIFICATION: Found ${transactions.docs.length} transactions for challenge "${challenge.title}"');

    double totalKg = 0;
    for (var doc in transactions.docs) {
      final data = doc.data();
      final type = data['type'] as String?;
      
      // Hitung baik dari pembelian (deposit) maupun sedekah (charity)
      if (type == 'deposit' || type == 'charity') {
        final items = data['items'] as List<dynamic>?;
        if (items != null) {
          for (var item in items) {
            totalKg += (item['quantity'] ?? 0).toDouble();
          }
        }
      }
    }

    final newStatus = totalKg >= challenge.targetKg 
        ? WasteChallengeStatus.completed.name 
        : (DateTime.now().isAfter(challenge.endDate) 
            ? WasteChallengeStatus.expired.name 
            : WasteChallengeStatus.active.name);

    await _challengesRef(tenantId).doc(challenge.id).update({
      'currentKg': totalKg,
      'status': newStatus,
    });
  }

  // Auto-sync all active challenges
  Future<void> updateAllActiveChallenges(String tenantId) async {
    final challenges = await _challengesRef(tenantId)
        .where('status', isEqualTo: WasteChallengeStatus.active.name)
        .get();
    
    for (var doc in challenges.docs) {
      final challenge = WasteChallengeModel.fromMap(doc.id, doc.data());
      await syncChallengeProgress(tenantId, challenge);
    }
  }

  // Delete a challenge
  Future<void> deleteChallenge(String tenantId, String challengeId) async {
    await _challengesRef(tenantId).doc(challengeId).delete();
  }
}
