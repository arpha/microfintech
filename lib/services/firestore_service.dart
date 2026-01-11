import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';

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

  // Get user's tenant ID
  Future<String?> getUserTenantId(String uid) async {
    final user = await findUserByUid(uid);
    return user?.tenantId;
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
    await _membersRef(tenantId).doc(memberId).delete();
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
}
