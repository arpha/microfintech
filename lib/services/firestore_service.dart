import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/data/models/emergency_alert_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ==================== TENANTS ====================
  
  CollectionReference<Map<String, dynamic>> get _tenantsRef => 
      _db.collection('tenants');

  Future<TenantModel> createTenant(TenantModel tenant) async {
    final docRef = await _tenantsRef.add(tenant.toMap());
    return TenantModel(
      id: docRef.id,
      name: tenant.name,
      logo: tenant.logo,
      createdBy: tenant.createdBy,
      createdAt: tenant.createdAt,
      config: tenant.config,
    );
  }

  Future<TenantModel?> getTenant(String tenantId) async {
    final doc = await _tenantsRef.doc(tenantId).get();
    if (!doc.exists) return null;
    return TenantModel.fromFirestore(doc);
  }

  // ==================== USERS ====================
  
  CollectionReference<Map<String, dynamic>> _usersRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('users');

  Future<void> createUser(String tenantId, UserModel user) async {
    await _usersRef(tenantId).doc(user.id).set(user.toMap());
  }

  Future<UserModel?> getUser(String tenantId, String userId) async {
    final doc = await _usersRef(tenantId).doc(userId).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  Stream<UserModel?> getUserStream(String tenantId, String userId) {
    return _usersRef(tenantId).doc(userId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    });
  }

  Stream<List<UserModel>> getUsersStream(String tenantId) {
    return _usersRef(tenantId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromFirestore(doc))
            .toList());
  }

  // Create user from Firebase Auth
  Future<void> createUserFromAuth(
    String tenantId,
    dynamic firebaseUser,
    String role,
  ) async {
    final user = UserModel(
      id: firebaseUser.uid,
      email: firebaseUser.email ?? '',
      name: firebaseUser.displayName ?? 'User',
      phone: firebaseUser.phoneNumber,
      photoUrl: firebaseUser.photoURL,
      tenantId: tenantId,
      role: UserRole.values.firstWhere(
        (r) => r.name == role,
        orElse: () => UserRole.anggota,
      ),
      status: UserStatus.active,
      createdAt: DateTime.now(),
    );
    await createUser(tenantId, user);
  }

  // Create pending user from Firebase Auth (for hybrid registration - no phone match)
  Future<void> createUserFromAuthPending(
    String tenantId,
    dynamic firebaseUser,
    String phone,
  ) async {
    final user = UserModel(
      id: firebaseUser.uid,
      email: firebaseUser.email ?? '',
      name: firebaseUser.displayName ?? 'User',
      phone: phone,
      photoUrl: firebaseUser.photoURL,
      tenantId: tenantId,
      role: UserRole.anggota,
      status: UserStatus.pending,
      createdAt: DateTime.now(),
    );
    await createUser(tenantId, user);
  }

  // Find user's tenant by searching all tenants
  Future<UserModel?> findUserByUid(String uid) async {
    final tenantsSnapshot = await _tenantsRef.get();
    
    for (var tenantDoc in tenantsSnapshot.docs) {
      final userDoc = await _usersRef(tenantDoc.id).doc(uid).get();
      if (userDoc.exists) {
        return UserModel.fromFirestore(userDoc);
      }
    }
    return null;
  }

  // Get all tenants the user belongs to
  // Get all tenants the user belongs to
  Future<List<Map<String, dynamic>>> getUserTenants(String uid) async {
    final tenantsSnapshot = await _tenantsRef.get();
    final List<Map<String, dynamic>> userTenants = [];
    
    for (var tenantDoc in tenantsSnapshot.docs) {
      final userDoc = await _usersRef(tenantDoc.id).doc(uid).get();
      if (userDoc.exists) {
        final userData = userDoc.data();
        userTenants.add({
          'tenantId': tenantDoc.id,
          'tenantName': tenantDoc.data()['name'],
          'role': userData?['role'] ?? 'anggota',
        });
      }
    }
    return userTenants;
  }

  // Get user's tenant ID (Legacy: returns first found)
  Future<String?> getUserTenantId(String uid) async {
    final tenants = await getUserTenants(uid);
    if (tenants.isEmpty) return null;
    return tenants.first['tenantId']; // Default to first
  }

  // ==================== MEMBERS ====================
  
  CollectionReference<Map<String, dynamic>> _membersRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('members');

  Future<MemberModel> createMember(String tenantId, MemberModel member) async {
    final docRef = await _membersRef(tenantId).add(member.toMap());
    return member.copyWith(id: docRef.id);
  }

  Stream<List<MemberModel>> getMembersStream(String tenantId) {
    return _membersRef(tenantId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => MemberModel.fromFirestore(doc))
            .toList());
  }

  Future<void> updateMember(String tenantId, MemberModel member) async {
    await _membersRef(tenantId).doc(member.id).update(member.toMap());
  }

  Future<void> deleteMember(String tenantId, String memberId) async {
    // 1. Get member data first to find linkedUserId
    final memberDoc = await _membersRef(tenantId).doc(memberId).get();
    if (!memberDoc.exists) return;
    
    final memberData = memberDoc.data();
    final linkedUserId = memberData?['linkedUserId'] as String?;

    // 2. Delete member
    await _membersRef(tenantId).doc(memberId).delete();

    // 3. If linked to a user, delete the user as well
    if (linkedUserId != null) {
      await _usersRef(tenantId).doc(linkedUserId).delete();
    }
  }

  // Find member by phone number (for hybrid registration matching)
  Future<MemberModel?> findMemberByPhone(String tenantId, String phone) async {
    final snapshot = await _membersRef(tenantId)
        .where('phone', isEqualTo: phone)
        .limit(1)
        .get();
    
    if (snapshot.docs.isEmpty) return null;
    return MemberModel.fromFirestore(snapshot.docs.first);
  }

  // Link user to member (after phone match or approval)
  Future<void> linkUserToMember(String tenantId, String userId, String memberId) async {
    // Update user with linkedMemberId
    await _usersRef(tenantId).doc(userId).update({'linkedMemberId': memberId});
    // Update member with linkedUserId
    await _membersRef(tenantId).doc(memberId).update({'linkedUserId': userId});
  }

  // Get pending users for admin approval
  Stream<List<UserModel>> getPendingUsersStream(String tenantId) {
    return _usersRef(tenantId)
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromFirestore(doc))
            .toList());
  }

  // Approve pending user and create member record
  Future<void> approveUser(String tenantId, String userId, {String? linkToMemberId}) async {
    await _usersRef(tenantId).doc(userId).update({
      'status': 'active',
      'linkedMemberId': linkToMemberId,
    });
    
    if (linkToMemberId != null) {
      await _membersRef(tenantId).doc(linkToMemberId).update({'linkedUserId': userId});
    }
  }

  // Reject pending user
  Future<void> rejectUser(String tenantId, String userId) async {
    await _usersRef(tenantId).doc(userId).update({'status': 'rejected'});
  }

  // Get current user data
  Future<UserModel?> getCurrentUser(String tenantId, String uid) async {
    final doc = await _usersRef(tenantId).doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  // Save FCM Device Token
  Future<void> saveDeviceToken(String tenantId, String uid, String token) async {
    await _usersRef(tenantId).doc(uid).update({
      'fcmToken': token,
      'lastTokenUpdate': Timestamp.now(),
    });
  }

  // ==================== CONTRIBUTIONS ====================
  
  CollectionReference<Map<String, dynamic>> _contributionsRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('contributions');

  Future<ContributionModel> createContribution(
    String tenantId, 
    ContributionModel contribution,
  ) async {
    final docRef = await _contributionsRef(tenantId).add(contribution.toMap());
    return contribution.copyWith(id: docRef.id);
  }

  Stream<List<ContributionModel>> getContributionsStream(
    String tenantId, {
    String? memberId,
    ContributionStatus? status,
  }) {
    Query<Map<String, dynamic>> query = _contributionsRef(tenantId);
    
    if (memberId != null) {
      query = query.where('memberId', isEqualTo: memberId);
    }
    if (status != null) {
      query = query.where('status', isEqualTo: status.name);
      // No orderBy when filtering by status to avoid composite index
    } else {
      // Only use orderBy when no status filter
      query = query.orderBy('periodDate', descending: true);
    }
    
    return query
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ContributionModel.fromFirestore(doc))
            .toList());
  }

  Future<void> updateContribution(
    String tenantId, 
    ContributionModel contribution,
  ) async {
    await _contributionsRef(tenantId)
        .doc(contribution.id)
        .update(contribution.toMap());
  }

  // ==================== PAYMENT VERIFICATION ====================

  // Get next unique code and increment counter (loops 1-99)
  Future<int> getNextUniqueCode(String tenantId) async {
    final tenant = await getTenant(tenantId);
    if (tenant == null) return 1;
    
    // Loop 1-99: after 99, goes back to 1
    final currentCounter = tenant.config.uniqueCodeCounter;
    final nextCode = (currentCounter % 99) + 1;
    
    // Update the counter in tenant config
    await _tenantsRef.doc(tenantId).update({
      'config.uniqueCodeCounter': currentCounter + 1,
    });
    
    return nextCode;
  }


  // Assign unique code to contributions when member opens payment page
  // Returns the unique code assigned (same for all contributions in the list)
  Future<int> assignUniqueCodeForPayment(
    String tenantId,
    List<String> contributionIds,
  ) async {
    // Check if first contribution already has a unique code
    final firstContrib = await getContribution(tenantId, contributionIds.first);
    if (firstContrib != null && firstContrib.uniqueCode > 0) {
      return firstContrib.uniqueCode; // Already assigned, return existing
    }

    // Generate new unique code
    final uniqueCode = await getNextUniqueCode(tenantId);
    
    // Update all contributions with the same unique code
    final batch = _db.batch();
    for (final id in contributionIds) {
      final docRef = _contributionsRef(tenantId).doc(id);
      batch.update(docRef, {'uniqueCode': uniqueCode});
    }
    await batch.commit();
    
    return uniqueCode;
  }

  // Member submits payment proof
  Future<void> submitPayment(
    String tenantId,
    String contributionId,
    String paymentProofUrl,
  ) async {
    await _contributionsRef(tenantId).doc(contributionId).update({
      'status': ContributionStatus.submitted.name,
      'paymentProofUrl': paymentProofUrl,
      'submittedAt': Timestamp.now(),
      'rejectReason': null, // Clear previous reject reason if any
    });
  }

  // Member submits bulk payment proof (uniqueCode already assigned when page opened)
  Future<void> submitBulkPayment(
    String tenantId,
    List<String> contributionIds,
    String paymentProofUrl,
  ) async {
    final batch = _db.batch();
    final submittedAt = Timestamp.now();

    for (final id in contributionIds) {
      final docRef = _contributionsRef(tenantId).doc(id);
      batch.update(docRef, {
        'status': ContributionStatus.submitted.name,
        'paymentProofUrl': paymentProofUrl,
        'submittedAt': submittedAt,
        'rejectReason': null,
      });
    }

    await batch.commit();
  }


  // Get pending payments for admin verification
  Stream<List<ContributionModel>> getPendingPaymentsStream(String tenantId) {
    return _contributionsRef(tenantId)
        .where('status', isEqualTo: ContributionStatus.submitted.name)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ContributionModel.fromFirestore(doc))
            .toList());
  }

  // Admin approves payment
  Future<void> approvePayment(
    String tenantId,
    String contributionId,
    String adminId,
  ) async {
    await _contributionsRef(tenantId).doc(contributionId).update({
      'status': ContributionStatus.paid.name,
      'paidAt': Timestamp.now(),
      'verifiedBy': adminId,
    });
  }

  // Admin approves bulk payment (grouped by unique code or manually selected)
  Future<void> approveBulkPayment(
    String tenantId,
    List<String> contributionIds,
    String adminId,
  ) async {
    final batch = _db.batch();
    final paidAt = Timestamp.now();

    for (final id in contributionIds) {
      final docRef = _contributionsRef(tenantId).doc(id);
      batch.update(docRef, {
        'status': ContributionStatus.paid.name,
        'paidAt': paidAt,
        'verifiedBy': adminId,
      });
    }
    await batch.commit();
  }

  // Admin rejects payment with reason
  Future<void> rejectPayment(
    String tenantId,
    String contributionId,
    String adminId,
    String reason,
  ) async {
    await _contributionsRef(tenantId).doc(contributionId).update({
      'status': ContributionStatus.rejected.name,
      'verifiedBy': adminId,
      'rejectReason': reason,
    });
  }

  // Admin rejects bulk payment
  Future<void> rejectBulkPayment(
    String tenantId,
    List<String> contributionIds,
    String adminId,
    String reason,
  ) async {
    final batch = _db.batch();

    for (final id in contributionIds) {
      final docRef = _contributionsRef(tenantId).doc(id);
      batch.update(docRef, {
        'status': ContributionStatus.rejected.name,
        'verifiedBy': adminId,
        'rejectReason': reason,
      });
    }
    await batch.commit();
  }

  // Update tenant config (for bank info, etc)
  Future<void> updateTenantConfig(String tenantId, TenantConfig config) async {
    await _tenantsRef.doc(tenantId).update({
      'config': config.toMap(),
    });
  }

  // Get single contribution
  Future<ContributionModel?> getContribution(String tenantId, String contributionId) async {
    final doc = await _contributionsRef(tenantId).doc(contributionId).get();
    if (!doc.exists) return null;
    return ContributionModel.fromFirestore(doc);
  }

  // ==================== ARISAN ====================
  
  CollectionReference<Map<String, dynamic>> _arisanRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('arisan');

  Future<ArisanModel> createArisan(String tenantId, ArisanModel arisan) async {
    final docRef = await _arisanRef(tenantId).add(arisan.toMap());
    return ArisanModel(
      id: docRef.id,
      name: arisan.name,
      tenantId: arisan.tenantId,
      amount: arisan.amount,
      frequency: arisan.frequency,
      memberIds: arisan.memberIds,
      rounds: arisan.rounds,
      status: arisan.status,
      startDate: arisan.startDate,
      endDate: arisan.endDate,
      createdAt: arisan.createdAt,
    );
  }

  Stream<List<ArisanModel>> getArisanStream(String tenantId) {
    return _arisanRef(tenantId)
        .where('status', isEqualTo: ArisanStatus.active.name)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ArisanModel.fromFirestore(doc))
            .toList());
  }

  Future<void> updateArisan(String tenantId, ArisanModel arisan) async {
    await _arisanRef(tenantId).doc(arisan.id).update(arisan.toMap());
  }

  // ==================== TRANSACTIONS ====================
  
  CollectionReference<Map<String, dynamic>> _transactionsRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('transactions');

  Future<TransactionModel> createTransaction(
    String tenantId, 
    TransactionModel transaction,
  ) async {
    final docRef = await _transactionsRef(tenantId).add(transaction.toMap());
    return TransactionModel(
      id: docRef.id,
      tenantId: transaction.tenantId,
      memberId: transaction.memberId,
      memberName: transaction.memberName,
      type: transaction.type,
      amount: transaction.amount,
      description: transaction.description,
      referenceId: transaction.referenceId,
      createdAt: transaction.createdAt,
      createdBy: transaction.createdBy,
    );
  }

  Stream<List<TransactionModel>> getTransactionsStream(
    String tenantId, {
    int limit = 50,
  }) {
    return _transactionsRef(tenantId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TransactionModel.fromFirestore(doc))
            .toList());
  }

  // ==================== DASHBOARD STATS ====================
  
  Future<Map<String, dynamic>> getDashboardStats(String tenantId) async {
    final membersSnapshot = await _membersRef(tenantId).get();
    final contributionsSnapshot = await _contributionsRef(tenantId)
        .where('status', isEqualTo: ContributionStatus.pending.name)
        .get();
    
    double totalBalance = 0;
    final transactionsSnapshot = await _transactionsRef(tenantId).get();
    for (var doc in transactionsSnapshot.docs) {
      final tx = TransactionModel.fromFirestore(doc);
      if (tx.isCredit) {
        totalBalance += tx.amount;
      } else {
        totalBalance -= tx.amount;
      }
    }

    return {
      'totalMembers': membersSnapshot.docs.length,
      'pendingContributions': contributionsSnapshot.docs.length,
      'totalBalance': totalBalance,
    };
  }

  // ==================== EMERGENCY ALERTS ====================
  
  CollectionReference<Map<String, dynamic>> _alertsRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('emergency_alerts');

  // Send emergency alert
  Future<EmergencyAlertModel> sendEmergencyAlert(
    String tenantId,
    EmergencyAlertModel alert,
  ) async {
    final docRef = await _alertsRef(tenantId).add(alert.toMap());
    return alert.copyWith(id: docRef.id);
  }

  // Get emergency alerts stream (active first, then by date)
  Stream<List<EmergencyAlertModel>> getEmergencyAlertsStream(String tenantId) {
    return _alertsRef(tenantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EmergencyAlertModel.fromFirestore(doc))
            .toList());
  }

  // Get active alerts count
  Stream<int> getActiveAlertsCount(String tenantId) {
    return _alertsRef(tenantId)
        .where('status', isEqualTo: AlertStatus.active.name)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  // Resolve emergency alert
  Future<void> resolveEmergencyAlert(
    String tenantId,
    String alertId,
    String resolvedBy,
  ) async {
    await _alertsRef(tenantId).doc(alertId).update({
      'status': AlertStatus.resolved.name,
      'resolvedAt': Timestamp.now(),
      'resolvedBy': resolvedBy,
    });
  }
}
