import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/data/models/emergency_alert_model.dart';
import 'package:microfintech/data/models/broadcast_model.dart';
import 'package:microfintech/data/models/audit_log_model.dart';
import 'package:microfintech/data/models/poll_model.dart';
import 'package:microfintech/data/models/event_model.dart';
import 'package:intl/intl.dart';

import 'package:microfintech/data/models/important_contact_model.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/data/models/order_list_model.dart'; // New
import 'package:microfintech/data/models/task_model.dart';
import 'package:microfintech/data/models/loyalty_point_model.dart';
import 'package:microfintech/data/models/feed_model.dart';
import 'package:microfintech/data/models/comment_model.dart';

class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ==================== EMERGENCY CONTACTS ====================

  CollectionReference<Map<String, dynamic>> _contactsRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('emergency_contacts');

  Future<void> createEmergencyContact(
    String tenantId,
    ImportantContactModel contact,
  ) async {
    await _contactsRef(tenantId).add(contact.toMap());
  }

  Stream<List<ImportantContactModel>> getEmergencyContactsStream(String tenantId) {
    return _contactsRef(tenantId)
        .orderBy('name')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ImportantContactModel.fromFirestore(doc))
            .toList());
  }

  Future<void> deleteEmergencyContact(String tenantId, String contactId) async {
    await _contactsRef(tenantId).doc(contactId).delete();
  }

  // ==================== EMERGENCY ALERTS ====================
  // (already defined _db above)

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
    String phone, {
    String? requestNote,
  }) async {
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
      requestNote: requestNote,
    );
    await createUser(tenantId, user);
  }

  Future<void> updateUser(String tenantId, String userId, Map<String, dynamic> data) async {
    await _usersRef(tenantId).doc(userId).update(data);
    
    // Sync with Member record if it exists
    if (data.containsKey('name') || data.containsKey('photoUrl')) {
      final user = await getUser(tenantId, userId);
      String? memberId = user?.linkedMemberId;
      
      // Fallback: search by linkedUserId if linkedMemberId is not in User doc
      if (memberId == null) {
        final member = await getMemberByUserId(tenantId, userId);
        memberId = member?.id;
      }

      if (memberId != null) {
        final Map<String, dynamic> memberUpdate = {};
        if (data.containsKey('name')) memberUpdate['name'] = data['name'];
        if (data.containsKey('photoUrl')) memberUpdate['photoUrl'] = data['photoUrl'];
        
        if (memberUpdate.isNotEmpty) {
          await _membersRef(tenantId).doc(memberId).update(memberUpdate);
        }
      }
    }
  }

  Future<void> updateTenantPremium(String tenantId, Map<String, dynamic> premiumData) async {
    await _tenantsRef.doc(tenantId).update(premiumData);
  }

  // Join tenant (create pending user)
  Future<void> joinTenant(String tenantId, UserModel user) async {
    await createUser(tenantId, user);
  }

  // Remove user from tenant (Leave tenant)
  Future<void> removeUserFromTenant(String tenantId, String userId) async {
    await _usersRef(tenantId).doc(userId).delete();
  }

  static final Map<String, bool> _globalPremiumCache = {};
  static final Map<String, DateTime> _globalPremiumCacheTime = {};

  // Clear global premium cache for a specific user
  void clearGlobalPremiumCache(String userId) {
    _globalPremiumCache.remove(userId);
    _globalPremiumCacheTime.remove(userId);
  }

  // Update user premium status across ALL tenants where the user is a member
  Future<void> updateUserPremiumGlobal(String userId, Map<String, dynamic> premiumData) async {
    try {
      final email = FirebaseAuth.instance.currentUser?.email;
      
      debugPrint('🔍 FirestoreService: Updating global premium for UID: $userId');

      // Clear cache first
      clearGlobalPremiumCache(userId);

      // 1. Get all tenants the user belongs to (robust for both email and phone users)
      final tenants = await getUserTenants(userId);
      debugPrint('🔍 FirestoreService: Found ${tenants.length} tenants for this user');

      if (tenants.isEmpty && (email == null || email.isEmpty)) {
        debugPrint('⚠️ FirestoreService: No tenants found and no email to search for.');
        return;
      }

      // 2. Build a set of unique (tenantId, userId/docId) to update
      // We start with the ones from getUserTenants
      final Set<String> processedTenants = {};

      for (var t in tenants) {
        final tenantId = t['tenantId'] as String?;
        if (tenantId == null) continue;
        
        processedTenants.add(tenantId);
        try {
          // Update User Doc (usually at ID == userId)
          await _usersRef(tenantId).doc(userId).update(premiumData);
          debugPrint('✅ Updated User doc in tenant: $tenantId');
          
          // Also try to find and update linked Member doc
          final userDoc = await _usersRef(tenantId).doc(userId).get();
          if (userDoc.exists) {
            String? memberId = userDoc.data()?['linkedMemberId'];
            if (memberId != null) {
              await _membersRef(tenantId).doc(memberId).update(premiumData);
              debugPrint('✅ Updated linked Member doc in tenant: $tenantId');
            }
          }
        } catch (e) {
          debugPrint('⚠️ Warning: Could not update docs in tenant $tenantId: $e');
        }
      }

      // 3. Fallback/Extra: Collection Group query by email (if email exists)
      // This catches user records that might not have been found by UID-based search
      if (email != null && email.isNotEmpty) {
        try {
          final groupSnapshot = await _db.collectionGroup('users')
              .where('email', isEqualTo: email)
              .get();
          
          for (var userDoc in groupSnapshot.docs) {
            final tenantId = userDoc.reference.parent.parent?.id;
            if (tenantId == null || processedTenants.contains(tenantId)) continue;
            
            try {
              await userDoc.reference.update(premiumData);
              debugPrint('✅ Updated discovered User doc in tenant (by email): $tenantId');
              
              String? memberId = userDoc.data()['linkedMemberId'];
              if (memberId != null) {
                await _membersRef(tenantId).doc(memberId).update(premiumData);
              }
            } catch (_) {}
          }
        } catch (e) {
          debugPrint('⚠️ Collection Group email search failed: $e');
        }
      }
      
      // Final cache clear just to be safe
      clearGlobalPremiumCache(userId);
      debugPrint('✅ Completed global premium update for $userId');
    } catch (e) {
      debugPrint('Error updating global premium: $e');
      rethrow;
    }
  }

  static List<String>? _cachedTenantIds;
  static DateTime? _tenantCacheTime;
  static final Map<String, Future<bool>> _inflightGlobalPremiumChecks = {};

  // Check if user has premium status in ANY tenant (global premium)
  Future<bool> getUserGlobalPremiumStatus(String userId) async {
    final now = DateTime.now();
    
    // 1. Check verified cache (last 5 mins)
    if (_globalPremiumCache.containsKey(userId) && 
        _globalPremiumCacheTime[userId] != null &&
        now.difference(_globalPremiumCacheTime[userId]!).inMinutes < 5) {
      return _globalPremiumCache[userId]!;
    }

    // 2. Deduplicate concurrent requests for same user
    if (_inflightGlobalPremiumChecks.containsKey(userId)) {
      return _inflightGlobalPremiumChecks[userId]!;
    }

    final future = () async {
      try {
        // 3. Get ONLY tenants where the user is a member
        final memberTenants = await getUserTenants(userId);
        
        bool hasPremium = false;
        for (var t in memberTenants) {
          final tenantId = t['tenantId'] as String?;
          if (tenantId == null) continue;

          final userDoc = await _usersRef(tenantId).doc(userId).get();
          if (userDoc.exists) {
            final userData = userDoc.data();
            if (userData != null) {
              final isPremium = userData['isPremium'] ?? false;
              if (isPremium) {
                final endDate = userData['premiumEndDate'];
                if (endDate == null) {
                  hasPremium = true;
                  break;
                }
                final premiumEndDate = (endDate as Timestamp).toDate();
                if (now.isBefore(premiumEndDate)) {
                  hasPremium = true;
                  break;
                }
              }
            }
          }
        }
        
        _globalPremiumCache[userId] = hasPremium;
        _globalPremiumCacheTime[userId] = now;
        return hasPremium;
      } catch (e) {
        debugPrint('Error checking global premium: $e');
        return false;
      } finally {
        _inflightGlobalPremiumChecks.remove(userId);
      }
    }();

    _inflightGlobalPremiumChecks[userId] = future;
    return future;
  }

  // Update user's contribution type
  Future<void> updateUserContributionType(
    String tenantId, 
    String userId, 
    UserContributionType newType, {
    String? headMemberId,
  }) async {
    final Map<String, dynamic> updateData = {
      'contributionType': newType.name,
    };
    
    // If changing to mandatory, remove head link
    if (newType == UserContributionType.mandatory) {
      updateData['householdHeadId'] = null;
    } else if (headMemberId != null) {
      updateData['householdHeadId'] = headMemberId;
    }
    
    await _usersRef(tenantId).doc(userId).update(updateData);

    // SYNC: Update linked MemberModel if exists
    final userDoc = await _usersRef(tenantId).doc(userId).get();
    if (userDoc.exists) {
      final user = UserModel.fromFirestore(userDoc);
      if (user.linkedMemberId != null) {
        await _membersRef(tenantId).doc(user.linkedMemberId).update({
          'contributionType': newType.name,
          'headMemberId': headMemberId,
        });
      }
    }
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
  Future<List<Map<String, dynamic>>> getUserTenants(String uid) async {
    final Map<String, Map<String, dynamic>> tenantMap = {};

    // 1. Fetch via tenants collection scan
    try {
      final tenantsSnapshot = await _db.collection('tenants').get().timeout(const Duration(seconds: 10));
      
      final futures = tenantsSnapshot.docs.map((tenantDoc) async {
        try {
          final userDoc = await tenantDoc.reference.collection('users').doc(uid).get();
          if (userDoc.exists) {
            final userData = userDoc.data()!;
            return {
              'tenantId': tenantDoc.id,
              'tenantName': tenantDoc.data()['name'] ?? 'Grup',
              'role': userData['role'] ?? 'anggota',
              'status': userData['status'] ?? 'pending',
              'isActive': userData['isActive'] ?? true,
            };
          }
        } catch (_) {}
        return null;
      }).toList();

      final results = await Future.wait(futures);
      for (var item in results) {
        if (item != null) {
          tenantMap[item['tenantId'] as String] = item;
        }
      }
    } catch (_) {}

    // 2. Query collectionGroup by user email directly from Firestore
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email != null && email.isNotEmpty) {
      try {
        final groupSnapshot = await _db.collectionGroup('users')
            .where('email', isEqualTo: email)
            .get()
            .timeout(const Duration(seconds: 5));

        for (var userDoc in groupSnapshot.docs) {
          final tenantRef = userDoc.reference.parent.parent;
          if (tenantRef == null) continue;
          if (!tenantMap.containsKey(tenantRef.id)) {
            try {
              final tenantDoc = await tenantRef.get();
              if (tenantDoc.exists) {
                final userData = userDoc.data();
                tenantMap[tenantRef.id] = {
                  'tenantId': tenantRef.id,
                  'tenantName': tenantDoc.data()?['name'] ?? 'Grup',
                  'role': userData['role'] ?? 'anggota',
                  'status': userData['status'] ?? 'pending',
                  'isActive': userData['isActive'] ?? true,
                };
              }
            } catch (_) {}
          }
        }
      } catch (_) {}
    }

    return tenantMap.values.toList();
  }

  // Get user's tenant ID (Returns first ACTIVE tenant)
  Future<String?> getUserTenantId(String uid) async {
    final tenants = await getUserTenants(uid);
    if (tenants.isEmpty) return null;
    
    // Find first active and enabled tenant
    final activeTenant = tenants.firstWhere(
      (t) => t['status'] == 'active' && (t['isActive'] ?? true),
      orElse: () => {},
    );
    
    if (activeTenant.isNotEmpty) {
      return activeTenant['tenantId'];
    }
    
    return null; // No active tenant found
  }

  // ==================== LOYALTY POINTS ====================

  Future<void> _addPoints(String tenantId, String memberId, int points, String category) async {
    if (points == 0) return;
    
    final docRef = _membersRef(tenantId).doc(memberId);
    final doc = await docRef.get();
    if (!doc.exists) return;
    
    final data = doc.data() as Map<String, dynamic>;
    final now = DateTime.now();
    final yearKey = now.year.toString();

    // Get current year's count for this category from nested map
    // Structure: yearly_counts: { "2026": { "announcement": 5 } }
    final yearlyCounts = data['yearly_counts'] as Map<String, dynamic>?;
    final categoryCounts = yearlyCounts?[yearKey] as Map<String, dynamic>?;
    final currentYearCount = (categoryCounts?[category] ?? 0) as int;

    if (currentYearCount >= 12) {
      debugPrint('DEBUG: Limit tahunan $category tercapai ($currentYearCount/12)');
      return; // Cap reached for current year
    }

    String? countField;
    String description = '';

    switch (category) {
      case 'payment':
        countField = 'paymentPointsCount';
        description = 'Bayar Iuran';
        break;
      case 'poll':
        countField = 'pollPointsCount';
        description = 'Partisipasi Polling';
        break;
      case 'event':
        countField = 'eventPointsCount';
        description = 'Hadir di Acara';
        break;
      case 'announcement':
        countField = 'announcementPointsCount';
        description = 'Membaca Pengumuman';
        break;
    }

    final expiredAt = now.add(const Duration(days: 365));
    final batch = _db.batch();

    // 1. Update member points and counters
    batch.update(docRef, {
      'points': FieldValue.increment(points),
      if (countField != null) countField: FieldValue.increment(1),
      'yearly_counts.$yearKey.$category': FieldValue.increment(1),
    });

    // 2. Add to history subcollection
    final historyRef = docRef.collection('loyalty_points').doc();
    batch.set(historyRef, {
      'points': points,
      'category': category,
      'description': description,
      'createdAt': Timestamp.fromDate(now),
      'expiredAt': Timestamp.fromDate(expiredAt),
    });

    await batch.commit();
  }

  Stream<List<LoyaltyPointModel>> getLoyaltyPointsStream(String tenantId, String memberId) {
    return _membersRef(tenantId)
        .doc(memberId)
        .collection('loyalty_points')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => LoyaltyPointModel.fromFirestore(doc))
            .toList());
  }


  Future<void> closeYearAndAwardStars(String tenantId) async {
    final membersSnapshot = await _membersRef(tenantId).get();
    if (membersSnapshot.docs.isEmpty) return;

    final members = membersSnapshot.docs
        .map((doc) => MemberModel.fromFirestore(doc))
        .toList();

    // 1. Find the member with the highest points
    members.sort((a, b) => b.points.compareTo(a.points));
    final topMember = members.first;

    final batch = _db.batch();

    // 2. Award star to top member
    if (topMember.points > 0) {
      batch.update(_membersRef(tenantId).doc(topMember.id), {
        'stars': FieldValue.increment(1),
      });
    }

    // 3. Reset all points and counters to 0
    for (final doc in membersSnapshot.docs) {
      batch.update(doc.reference, {
        'points': 0,
        'paymentPointsCount': 0,
        'pollPointsCount': 0,
        'eventPointsCount': 0,
        'announcementPointsCount': 0,
      });
    }

    await batch.commit();
  }

  Future<MemberModel?> getMemberByUserId(String tenantId, String userId) async {
    final snapshot = await _membersRef(tenantId)
        .where('linkedUserId', isEqualTo: userId)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return MemberModel.fromFirestore(snapshot.docs.first);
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

  Future<MemberModel?> getMember(String tenantId, String memberId) async {
    final doc = await _membersRef(tenantId).doc(memberId).get();
    if (!doc.exists) return null;
    return MemberModel.fromFirestore(doc);
  }

  Stream<MemberModel?> getMemberStream(String tenantId, String memberId) {
    return _membersRef(tenantId).doc(memberId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return MemberModel.fromFirestore(doc);
    });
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
  Future<void> approveUser(
    String tenantId, 
    String userId, {
    String? linkToMemberId,
    UserContributionType contributionType = UserContributionType.mandatory,
    String? householdHeadId,
  }) async {
    await _usersRef(tenantId).doc(userId).update({
      'status': 'active',
      'linkedMemberId': linkToMemberId,
      'contributionType': contributionType.name,
      'householdHeadId': householdHeadId,
    });
    
    if (linkToMemberId != null) {
      await _membersRef(tenantId).doc(linkToMemberId).update({
        'linkedUserId': userId,
        'contributionType': contributionType.name,
        'headMemberId': householdHeadId,
        'isActive': true, // Ensure reactivated if linked
      });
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

  // Save FCM Device Token to SINGLE Tenant
  Future<void> saveDeviceToken(String tenantId, String uid, String token) async {
    await _usersRef(tenantId).doc(uid).update({
      'fcmToken': token,
      'lastTokenUpdate': Timestamp.now(),
    });
  }

  // Save FCM Device Token to ALL User Tenants (for multi-tenant notification support)
  Future<void> saveDeviceTokenToAllTenants(String uid, String token) async {
    final tenants = await getUserTenants(uid);
    
    for (var tenant in tenants) {
      final tenantId = tenant['tenantId'] as String?;
      final status = tenant['status'] as String?;
      
      // Only save to active tenants
      if (tenantId != null && status == 'active') {
        try {
          await _usersRef(tenantId).doc(uid).update({
            'fcmToken': token,
            'lastTokenUpdate': Timestamp.now(),
          });
        } catch (e) {
          print('Failed to save FCM token to tenant $tenantId: $e');
        }
      }
    }
  }

  // Update user role
  Future<void> updateUserRole(String tenantId, String userId, UserRole newRole) async {
    await _usersRef(tenantId).doc(userId).update({
      'role': newRole.name,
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
    
    // Award Points if already paid (e.g., manual entry marked as paid)
    if (contribution.status == ContributionStatus.paid) {
      final tenant = await getTenant(tenantId);
      if (tenant != null) {
        final now = DateTime.now();
        final dueDate = DateTime(
          contribution.periodDate.year,
          contribution.periodDate.month,
          tenant.config.contributionDueDay,
          23, 59, 59,
        );

        final points = now.isBefore(dueDate) || now.isAtSameMomentAs(dueDate) ? 20 : 10;
        await _addPoints(tenantId, contribution.memberId, points, 'payment');
      }
    }
    
    return contribution.copyWith(id: docRef.id);
  }

  Stream<List<ContributionModel>> getContributionsStream(
    String tenantId, {
    String? memberId,
    ContributionStatus? status,
    List<ContributionStatus>? statuses,
  }) {
    Query<Map<String, dynamic>> query = _contributionsRef(tenantId);
    
    if (memberId != null) {
      query = query.where('memberId', isEqualTo: memberId);
    }
    if (status != null) {
      query = query.where('status', isEqualTo: status.name);
    } else if (statuses != null && statuses.isNotEmpty) {
      query = query.where('status', whereIn: statuses.map((e) => e.name).toList());
    }
    
    // Only use orderBy when no filters (except tenantId) to avoid composite index requirements
    if (memberId == null && status == null && (statuses == null || statuses.isEmpty)) {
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

  // ==================== PAYMENT GATEWAY (MIDTRANS) ====================

  CollectionReference<Map<String, dynamic>> _paymentOrdersRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('payment_orders');

  Future<void> createPaymentOrder({
    required String tenantId,
    required String orderId,
    required List<String> contributionIds,
    required double totalAmount,
    required double baseAmount,
    required double serviceFee,
    required double maintenanceFee,
    required String paymentMethodId,
    required String memberId,
    required String memberName,
    String status = 'pending',
  }) async {
    await _paymentOrdersRef(tenantId).doc(orderId).set({
      'orderId': orderId,
      'contributionIds': contributionIds,
      'totalAmount': totalAmount,
      'baseAmount': baseAmount,
      'serviceFee': serviceFee,
      'maintenanceFee': maintenanceFee,
      'paymentMethodId': paymentMethodId,
      'memberId': memberId,
      'memberName': memberName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>?> getPaymentOrder(String tenantId, String orderId) async {
    final doc = await _paymentOrdersRef(tenantId).doc(orderId).get();
    return doc.data();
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
    final contribution = await getContribution(tenantId, contributionId);
    if (contribution == null) return;

    await _contributionsRef(tenantId).doc(contributionId).update({
      'status': ContributionStatus.paid.name,
      'paidAt': Timestamp.now(),
      'verifiedBy': adminId,
    });

    // Award Points
    final tenant = await getTenant(tenantId);
    if (tenant != null) {
      // Use submittedAt if available, otherwise use now (manual pay case)
      final referenceDate = contribution.submittedAt ?? DateTime.now();
      
      final dueDate = DateTime(
        contribution.periodDate.year,
        contribution.periodDate.month,
        tenant.config.contributionDueDay,
        23, 59, 59,
      );

      final points = referenceDate.isBefore(dueDate) || referenceDate.isAtSameMomentAs(dueDate) ? 20 : 10;
      await _addPoints(tenantId, contribution.memberId, points, 'payment');
    }
  }

  // Admin approves bulk payment (grouped by unique code or manually selected)
  Future<void> approveBulkPayment(
    String tenantId,
    List<String> contributionIds,
    String adminId,
  ) async {
    final batch = _db.batch();
    final paidAt = Timestamp.now();
    final tenant = await getTenant(tenantId);

    for (final id in contributionIds) {
      final contribution = await getContribution(tenantId, id);
      if (contribution == null) continue;

      final docRef = _contributionsRef(tenantId).doc(id);
      batch.update(docRef, {
        'status': ContributionStatus.paid.name,
        'paidAt': paidAt,
        'verifiedBy': adminId,
      });

      // Award Points for each month
      if (tenant != null) {
        final submittedAt = contribution.submittedAt ?? DateTime.now();
        final dueDate = DateTime(
          contribution.periodDate.year,
          contribution.periodDate.month,
          tenant.config.contributionDueDay,
          23, 59, 59,
        );
        final points = submittedAt.isBefore(dueDate) || submittedAt.isAtSameMomentAs(dueDate) ? 20 : 10;
        
        // We cannot easily use FieldValue.increment with cap in a batch without reading current count.
        // For simplicity, we call _addPoints directly which does its own await.
        // This is safe because approveBulkPayment is usually called for small lists.
        await _addPoints(tenantId, contribution.memberId, points, 'payment');
      }
    }
    await batch.commit();
  }

  // Specialized method for manual admin mark as paid (for points system consistency)
  Future<void> markContributionAsPaid(
    String tenantId,
    ContributionModel contribution,
    String? notes,
  ) async {
    final updated = contribution.copyWith(
      status: ContributionStatus.paid,
      paidAt: DateTime.now(),
      notes: notes,
    );
    
    await updateContribution(tenantId, updated);
    
    // Award Points
    final tenant = await getTenant(tenantId);
    if (tenant != null) {
      // For manual pay, reference date is now
      final now = DateTime.now();
      
      final dueDate = DateTime(
        contribution.periodDate.year,
        contribution.periodDate.month,
        tenant.config.contributionDueDay,
        23, 59, 59,
      );

      final points = now.isBefore(dueDate) || now.isAtSameMomentAs(dueDate) ? 20 : 10;
      await _addPoints(tenantId, contribution.memberId, points, 'payment');
    }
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

  // Update tenant info (top level fields like name)
  Future<void> updateTenantInfo(String tenantId, {String? name}) async {
    final updates = <String, dynamic>{};
    if (name != null) updates['name'] = name;
    
    if (updates.isNotEmpty) {
      await _tenantsRef.doc(tenantId).update(updates);
    }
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
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => ArisanModel.fromFirestore(doc))
              .toList();
          // Sort: active first, then completed
          list.sort((a, b) {
            if (a.status == ArisanStatus.active && b.status != ArisanStatus.active) return -1;
            if (a.status != ArisanStatus.active && b.status == ArisanStatus.active) return 1;
            return b.createdAt.compareTo(a.createdAt);
          });
          return list;
        });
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
      paymentMethod: transaction.paymentMethod,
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
    
    double manualBalance = 0;
    double virtualBalance = 0;
    final transactionsSnapshot = await _transactionsRef(tenantId).get();
    for (var doc in transactionsSnapshot.docs) {
      final tx = TransactionModel.fromFirestore(doc);
      if (tx.paymentMethod == PaymentMethod.midtrans) {
        if (tx.isCredit) {
          virtualBalance += tx.amount;
        } else {
          virtualBalance -= tx.amount;
        }
      } else {
        if (tx.isCredit) {
          manualBalance += tx.amount;
        } else {
          manualBalance -= tx.amount;
        }
      }
    }

    return {
      'totalMembers': membersSnapshot.docs.length,
      'pendingContributions': contributionsSnapshot.docs.length,
      'totalBalance': manualBalance,
      'virtualBalance': virtualBalance,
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

  // ==================== BROADCASTS ====================

  CollectionReference<Map<String, dynamic>> _broadcastsRef(String tenantId) => 
      _tenantsRef.doc(tenantId).collection('broadcasts');

  Future<void> createBroadcast(String tenantId, BroadcastModel broadcast) async {
    await _broadcastsRef(tenantId).add(broadcast.toMap());
  }

  Future<int> getBroadcastCountRange(String tenantId, DateTime start, DateTime end) async {
    final query = await _broadcastsRef(tenantId)
        .where('createdAt', isGreaterThanOrEqualTo: start)
        .where('createdAt', isLessThanOrEqualTo: end)
        .get();
    return query.docs.length;
  }

  Stream<List<BroadcastModel>> getBroadcastsStream(String tenantId) {
    return _broadcastsRef(tenantId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => BroadcastModel.fromFirestore(doc))
            .toList());
  }

  Stream<List<BroadcastModel>> getBroadcastsByDateStream(String tenantId, DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day, 0, 0, 0);
    final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);
    
    return _broadcastsRef(tenantId)
        .where('createdAt', isGreaterThanOrEqualTo: startOfDay)
        .where('createdAt', isLessThanOrEqualTo: endOfDay)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => BroadcastModel.fromFirestore(doc))
          .toList();
    });
  }

  // Dismiss a broadcast for a specific user
  Future<void> dismissBroadcast(String tenantId, String broadcastId, String userId) async {
    await _broadcastsRef(tenantId).doc(broadcastId).update({
      'dismissedBy': FieldValue.arrayUnion([userId]),
    });
  }

  // Mark broadcast as read and award points
  Future<void> markBroadcastAsRead(String tenantId, String broadcastId, String memberId) async {
    final docRef = _broadcastsRef(tenantId).doc(broadcastId);
    final doc = await docRef.get();
    if (!doc.exists) return;

    final broadcast = BroadcastModel.fromFirestore(doc);
    if (!broadcast.readBy.contains(memberId)) {
      await docRef.update({
        'readBy': FieldValue.arrayUnion([memberId]),
      });

      // Award points only if read within 3 days (72 hours) of creation
      final now = DateTime.now();
      final differenceInHours = now.difference(broadcast.createdAt).inHours;

      debugPrint('DEBUG: Membaca Informasi "${broadcast.title}"');
      debugPrint('DEBUG: Dibuat: ${broadcast.createdAt}');
      debugPrint('DEBUG: Sekarang: $now');
      debugPrint('DEBUG: Selisih Jam: $differenceInHours');

      if (differenceInHours <= 72) {
        debugPrint('DEBUG: Mendapatkan Poin (72 jam)');
        await _addPoints(tenantId, memberId, 10, 'announcement');
      } else {
        debugPrint('DEBUG: TIDAK mendapatkan poin (Lewat 3 hari)');
      }
    }
  }

  // ============ AUDIT LOGS ============

  CollectionReference _auditLogsRef(String tenantId) =>
      _db.collection('tenants').doc(tenantId).collection('audit_logs');

  Future<void> createAuditLog(String tenantId, AuditLogModel log) async {
    await _auditLogsRef(tenantId).add(log.toMap());
  }


  Stream<List<AuditLogModel>> getAuditLogsStream(String tenantId, {String? memberId}) {
    Query query = _auditLogsRef(tenantId);
    
    if (memberId != null) {
      query = query.where('targetId', isEqualTo: memberId);
    } else {
      query = query.orderBy('createdAt', descending: true);
    }
    
    return query.limit(100).snapshots().map((snapshot) => 
      snapshot.docs.map((doc) => AuditLogModel.fromFirestore(doc)).toList()
    );
  }

  Future<List<AuditLogModel>> getAuditLogsForContribution(String tenantId, String contributionId) async {
    final snapshot = await _auditLogsRef(tenantId)
        .where('targetId', isEqualTo: contributionId)
        .get();
    
    final logs = snapshot.docs.map((doc) => AuditLogModel.fromFirestore(doc)).toList();
    // Sort locally to avoid index requirement
    logs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return logs;
  }

  // Delete contribution (for admin error correction)
  Future<void> deleteContribution(String tenantId, String contributionId) async {
    await _contributionsRef(tenantId).doc(contributionId).delete();
  }

  // Update the unique code counter in tenant config
  Future<void> updateTenantUniqueCodeCounter(String tenantId, int newCounter) async {
    await _tenantsRef.doc(tenantId).update({
      'config.uniqueCodeCounter': newCounter,
    });
  }

  // ==================== POLLS ====================

  CollectionReference<Map<String, dynamic>> _pollsRef(String tenantId) =>
      _tenantsRef.doc(tenantId).collection('polls');

  CollectionReference<Map<String, dynamic>> _pollVotesRef(String tenantId, String pollId) =>
      _pollsRef(tenantId).doc(pollId).collection('votes');

  Future<PollModel> createPoll(String tenantId, PollModel poll) async {
    final docRef = await _pollsRef(tenantId).add(poll.toMap());
    return PollModel(
      id: docRef.id,
      tenantId: poll.tenantId,
      title: poll.title,
      description: poll.description,
      options: poll.options,
      createdBy: poll.createdBy,
      creatorName: poll.creatorName,
      createdAt: poll.createdAt,
      deadline: poll.deadline,
      isActive: poll.isActive,
    );
  }

  Future<void> updatePoll(String tenantId, PollModel poll) async {
    await _pollsRef(tenantId).doc(poll.id).update(poll.toMap());
  }

  Stream<List<PollModel>> getPollsStream(String tenantId) {
    return _pollsRef(tenantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PollModel.fromFirestore(doc))
            .toList());
  }

  Future<PollModel?> getPoll(String tenantId, String pollId) async {
    final doc = await _pollsRef(tenantId).doc(pollId).get();
    if (!doc.exists) return null;
    return PollModel.fromFirestore(doc);
  }

  Stream<List<PollVote>> getPollVotesStream(String tenantId, String pollId) {
    return _pollVotesRef(tenantId, pollId)
        .orderBy('votedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PollVote.fromFirestore(doc))
            .toList());
  }

  Future<bool> hasUserVoted(String tenantId, String pollId, String memberId) async {
    final snapshot = await _pollVotesRef(tenantId, pollId)
        .where('memberId', isEqualTo: memberId)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }

  Future<void> submitVote(String tenantId, String pollId, PollVote vote) async {
    await _pollVotesRef(tenantId, pollId).doc(vote.memberId).set(vote.toMap());
    
    // Award 10 Points for Voting
    await _addPoints(tenantId, vote.memberId, 10, 'poll');
  }

  Future<void> closePoll(String tenantId, String pollId) async {
    await _pollsRef(tenantId).doc(pollId).update({'isActive': false});
  }

  Future<void> deletePoll(String tenantId, String pollId) async {
    // Delete all votes first
    final votes = await _pollVotesRef(tenantId, pollId).get();
    for (var vote in votes.docs) {
      await vote.reference.delete();
    }
    // Delete poll
    await _pollsRef(tenantId).doc(pollId).delete();
  }

  // ==================== EVENTS ====================

  CollectionReference<Map<String, dynamic>> _eventsRef(String tenantId) =>
      _tenantsRef.doc(tenantId).collection('events');

  CollectionReference<Map<String, dynamic>> _attendanceRef(String tenantId, String eventId) =>
      _eventsRef(tenantId).doc(eventId).collection('attendance');

  Future<EventModel> createEvent(String tenantId, EventModel event) async {
    final docRef = await _eventsRef(tenantId).add(event.toMap());
    return EventModel(
      id: docRef.id,
      tenantId: event.tenantId,
      title: event.title,
      description: event.description,
      eventType: event.eventType,
      attendanceMode: event.attendanceMode,
      location: event.location,
      onlineLink: event.onlineLink,
      eventDate: event.eventDate,
      createdBy: event.createdBy,
      creatorName: event.creatorName,
      createdAt: event.createdAt,
      isActive: event.isActive,
    );
  }

  Stream<List<EventModel>> getEventsStream(String tenantId) {
    return _eventsRef(tenantId)
        .orderBy('eventDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => EventModel.fromFirestore(doc))
            .toList());
  }

  Future<EventModel?> getEvent(String tenantId, String eventId) async {
    final doc = await _eventsRef(tenantId).doc(eventId).get();
    if (!doc.exists) return null;
    return EventModel.fromFirestore(doc);
  }

  Stream<List<AttendanceRecord>> getAttendanceStream(String tenantId, String eventId) {
    return _attendanceRef(tenantId, eventId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AttendanceRecord.fromFirestore(doc))
            .toList());
  }

  Future<AttendanceRecord?> getMyAttendance(String tenantId, String eventId, String memberId) async {
    final doc = await _attendanceRef(tenantId, eventId).doc(memberId).get();
    if (!doc.exists) return null;
    return AttendanceRecord.fromFirestore(doc);
  }

  Future<void> checkIn(String tenantId, String eventId, AttendanceRecord record) async {
    // Unique ID based on type and memberId to allow both RSVP and Presence for one member
    final docId = '${record.type.name}_${record.memberId}';
    await _attendanceRef(tenantId, eventId).doc(docId).set(record.toMap());
    
    // Award Points
    int points = 0;
    if (record.type == AttendanceType.presence) {
      if (record.status == AttendanceStatus.hadir) {
        points = 10;
      } else if (record.status == AttendanceStatus.izin) {
        points = 5;
      }
    } else if (record.type == AttendanceType.rsvp) {
      // RSVP points (smaller reward for intention)
      points = 5;
    }

    if (points > 0) {
      await _addPoints(tenantId, record.memberId, points, 'event');
    }
  }

  Future<void> updateAttendance(String tenantId, String eventId, AttendanceRecord record) async {
    await _attendanceRef(tenantId, eventId).doc(record.memberId).update(record.toMap());
  }

  Future<void> deleteEvent(String tenantId, String eventId) async {
    // Delete all attendance records first
    final attendance = await _attendanceRef(tenantId, eventId).get();
    for (var record in attendance.docs) {
      await record.reference.delete();
    }
    // Delete event
    await _eventsRef(tenantId).doc(eventId).delete();
  }

  // ==================== MEMBER STATS ====================

  Future<Map<String, dynamic>> getMemberPersonalStats(String tenantId, String memberId) async {
    final now = DateTime.now();
    final startOfYear = DateTime(now.year, 1, 1);
    
    // 1. Points (Current balance)
    final member = await getMember(tenantId, memberId);
    final points = member?.points ?? 0;

    // 2. Voting Participation
    int votingPercentage = 100;
    try {
      final pollsSnapshot = await _pollsRef(tenantId)
          .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfYear))
          .get();
      final totalPolls = pollsSnapshot.docs.length;
      int votedPolls = 0;
      
      for (var pollDoc in pollsSnapshot.docs) {
        final voted = await hasUserVoted(tenantId, pollDoc.id, memberId);
        if (voted) votedPolls++;
      }
      votingPercentage = totalPolls > 0 ? (votedPolls / totalPolls * 100).round() : 100;
    } catch (e) {
      // If voting stats fail, default to 100%
      debugPrint('Error fetching voting stats: $e');
    }

    // 3. Event Attendance
    int attendancePercentage = 100;
    try {
      final eventsSnapshot = await _eventsRef(tenantId)
          .where('eventDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfYear))
          .get();
      final totalEvents = eventsSnapshot.docs.length;
      int attendedEvents = 0;

      for (var eventDoc in eventsSnapshot.docs) {
        final attendance = await getMyAttendance(tenantId, eventDoc.id, memberId);
        if (attendance != null && attendance.status == AttendanceStatus.hadir) {
          attendedEvents++;
        }
      }
      attendancePercentage = totalEvents > 0 ? (attendedEvents / totalEvents * 100).round() : 100;
    } catch (e) {
      // If attendance stats fail, default to 100%
      debugPrint('Error fetching attendance stats: $e');
    }

    // 4. Payment Timeliness & Arrears
    int onTimePayments = 0;
    int arrearsCount = 0;
    double arrearsAmount = 0;
    int paymentPercentage = 0;

    try {
      final contributionsSnapshot = await _contributionsRef(tenantId)
          .where('memberId', isEqualTo: memberId)
          .get();

      final tenant = await getTenant(tenantId);
      final dueDay = tenant?.config.contributionDueDay ?? 10;

      for (var doc in contributionsSnapshot.docs) {
        final contrib = ContributionModel.fromFirestore(doc);
        
        // We only count based on periodDate in current year
        if (contrib.periodDate.isBefore(startOfYear)) continue;

        if (contrib.status == ContributionStatus.paid) {
          final dueDate = DateTime(contrib.periodDate.year, contrib.periodDate.month, dueDay, 23, 59, 59);
          if (contrib.paidAt != null && (contrib.paidAt!.isBefore(dueDate) || contrib.paidAt!.isAtSameMomentAs(dueDate))) {
            onTimePayments++;
          }
        } else if (contrib.status == ContributionStatus.pending || contrib.status == ContributionStatus.rejected) {
          arrearsCount++;
          arrearsAmount += contrib.amount;
        }
      }

      paymentPercentage = ((onTimePayments / 12) * 100).round();
    } catch (e) {
      debugPrint('Error fetching payment stats: $e');
    }

    return {
      'points': points,
      'badge': member?.loyaltyBadge ?? '-',
      'votingPercentage': votingPercentage,
      'attendancePercentage': attendancePercentage,
      'paymentPercentage': paymentPercentage,
      'arrearsCount': arrearsCount,
      'arrearsAmount': arrearsAmount,
    };
  }

  // ==================== MARKETPLACE ====================

  CollectionReference<Map<String, dynamic>> _productsRef(String tenantId) =>
      _tenantsRef.doc(tenantId).collection('products');

  Future<void> createProduct(String tenantId, ProductModel product) async {
    final productToCreate = product.pushedAt == null 
        ? product.copyWith(pushedAt: product.createdAt) 
        : product;
    await _productsRef(tenantId).add(productToCreate.toMap());
  }

  Stream<List<ProductModel>> getProductsStream(
    String tenantId, {
    MarketplaceTransactionType? type,
    String? category,
    String? sellerId,
  }) {
    Query<Map<String, dynamic>> query = _productsRef(tenantId);

    if (sellerId != null) {
      query = query.where('sellerId', isEqualTo: sellerId);
    } else {
      query = query.where('isActive', isEqualTo: true).where('isArchived', isEqualTo: false);
    }

    if (type != null) {
      query = query.where('transactionType', isEqualTo: type.name);
    }

    if (category != null && category != 'Semua') {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots().asyncMap((snapshot) async {
      final Iterable<Future<Map<String, dynamic>>> productFutures = snapshot.docs.map((doc) async {
        var product = ProductModel.fromFirestore(doc);
        int points = 0;
        bool isPremium = false;

        try {
          final member = await getMemberByUserId(tenantId, product.sellerId);
          points = member?.points ?? 0;
          // Use global premium check (active in ANY tenant)
          isPremium = await getUserGlobalPremiumStatus(product.sellerId);
          product = product.copyWith(isSellerPremium: isPremium);
        } catch (_) {}

        return {
          'product': product,
          'points': points,
        };
      });

      List<Map<String, dynamic>> products = await Future.wait(productFutures);

      // Soft-Hide: For public view (sellerId == null), limit non-premium sellers to 3 newest ads
      if (sellerId == null) {
        // Group products by seller
        final Map<String, List<Map<String, dynamic>>> sellerProducts = {};
        for (var item in products) {
          final product = item['product'] as ProductModel;
          sellerProducts.putIfAbsent(product.sellerId, () => []).add(item);
        }

        // Filter: premium sellers keep all, non-premium keep only 3 newest
        final List<Map<String, dynamic>> filteredProducts = [];
        for (var entry in sellerProducts.entries) {
          var sellerAds = entry.value;
          final isPremiumSeller = sellerAds.isNotEmpty && 
              (sellerAds.first['product'] as ProductModel).isSellerPremium;

          if (!isPremiumSeller && sellerAds.length > 3) {
            // Sort by pushedAt/createdAt descending and take only 3
            sellerAds.sort((a, b) {
              final productA = a['product'] as ProductModel;
              final productB = b['product'] as ProductModel;
              final dateA = productA.pushedAt ?? productA.createdAt;
              final dateB = productB.pushedAt ?? productB.createdAt;
              return dateB.compareTo(dateA);
            });
            sellerAds = sellerAds.take(3).toList();
          }
          filteredProducts.addAll(sellerAds);
        }
        products = filteredProducts;
      }

      // Sort by Premium (First), then Points (Desc), then CreatedAt (Desc)
      products.sort((a, b) {
        final productA = a['product'] as ProductModel;
        final productB = b['product'] as ProductModel;

        // Premium status priority
        if (productB.isSellerPremium != productA.isSellerPremium) {
          return productB.isSellerPremium ? 1 : -1;
        }

        final pointsCompare = (b['points'] as int).compareTo(a['points'] as int);
        if (pointsCompare != 0) return pointsCompare;
        
        return productB.createdAt.compareTo(productA.createdAt);
      });

      return products.map((e) => e['product'] as ProductModel).toList();
    });
  }

  Future<ProductModel?> getProduct(String tenantId, String productId) async {
    final doc = await _productsRef(tenantId).doc(productId).get();
    if (!doc.exists) return null;
    var product = ProductModel.fromFirestore(doc);
    try {
      final isPremium = await getUserGlobalPremiumStatus(product.sellerId);
      if (isPremium) {
        product = product.copyWith(isSellerPremium: true);
      }
    } catch (_) {}
    return product;
  }

  Stream<ProductModel?> getProductStream(String tenantId, String productId) {
    return _productsRef(tenantId).doc(productId).snapshots().asyncMap((doc) async {
      if (!doc.exists) return null;
      var product = ProductModel.fromFirestore(doc);
      try {
        final isPremium = await getUserGlobalPremiumStatus(product.sellerId);
        if (isPremium) {
          product = product.copyWith(isSellerPremium: true);
        }
      } catch (_) {}
      return product;
    });
  }

  Future<int> getUserProductsCount(String tenantId, String userId) async {
    final snapshot = await _productsRef(tenantId)
        .where('sellerId', isEqualTo: userId)
        .where('isArchived', isEqualTo: false)
        .where('isActive', isEqualTo: true)
        .get();
    return snapshot.docs.length;
  }

  Future<void> updateProduct(String tenantId, ProductModel product) async {
    await _productsRef(tenantId).doc(product.id).update(product.toMap());
  }

  Future<void> deleteProduct(String tenantId, String productId) async {
    await _productsRef(tenantId).doc(productId).delete();
  }

  Future<void> incrementProductViewCount(String tenantId, String productId) async {
    final monthKey = DateFormat('yyyy-MM').format(DateTime.now());
    await _productsRef(tenantId).doc(productId).update({
      'viewCount': FieldValue.increment(1),
      'monthlyViews.$monthKey': FieldValue.increment(1),
    });
  }

  Future<void> reopenProduct(String tenantId, String productId, DateTime newDeadline) async {
    await _productsRef(tenantId).doc(productId).update({
      'poDeadline': Timestamp.fromDate(newDeadline),
      'status': ProductStatus.open.name,
      'lastResetAt': FieldValue.serverTimestamp(),
      'pushedAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<ProductModel>> getProductsByDateStream(String tenantId, DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day, 0, 0, 0);
    final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);
    
    return _productsRef(tenantId)
        .where('isArchived', isEqualTo: false)
        .where('pushedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('pushedAt', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .snapshots()
        .asyncMap((snapshot) async {
      final productFutures = snapshot.docs.map((doc) async {
        var product = ProductModel.fromFirestore(doc);
        if (!product.isActive) return null;

        try {
          final isPremium = await getUserGlobalPremiumStatus(product.sellerId);
          if (isPremium) {
            product = product.copyWith(isSellerPremium: true);
          }
        } catch (_) {}
        return product;
      });

      final results = await Future.wait(productFutures);
      final activeProducts = results.whereType<ProductModel>().toList();

      // Group by seller for Soft-Hide
      final Map<String, List<ProductModel>> sellerMap = {};
      for (var p in activeProducts) {
        sellerMap.putIfAbsent(p.sellerId, () => []).add(p);
      }

      final List<ProductModel> filtered = [];
      for (var entry in sellerMap.entries) {
        var sellerAds = entry.value;
        final isPremium = sellerAds.first.isSellerPremium;

        if (!isPremium && sellerAds.length > 3) {
          sellerAds.sort((a, b) {
            final dateA = a.pushedAt ?? a.createdAt;
            final dateB = b.pushedAt ?? b.createdAt;
            return dateB.compareTo(dateA);
          });
          sellerAds = sellerAds.take(3).toList();
        }
        filtered.addAll(sellerAds);
      }

      // Final sort: Premium first, then Newest first
      filtered.sort((a, b) {
        if (b.isSellerPremium != a.isSellerPremium) {
          return b.isSellerPremium ? 1 : -1;
        }
        final dateA = a.pushedAt ?? a.createdAt;
        final dateB = b.pushedAt ?? b.createdAt;
        return dateB.compareTo(dateA);
      });

      return filtered;
    });
  }

  Future<void> archiveAllActiveProducts(String tenantId, String userId) async {
    final snapshot = await _productsRef(tenantId)
        .where('sellerId', isEqualTo: userId)
        .where('isArchived', isEqualTo: false)
        .get();
    
    if (snapshot.docs.isNotEmpty) {
      final batch = _db.batch();
      for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isArchived': true});
      }
      await batch.commit();
    }
  }

  // ==================== MARKETPLACE ORDERS (PO LIST) ====================

  CollectionReference<Map<String, dynamic>> _productOrdersRef(String tenantId, String productId) =>
      _productsRef(tenantId).doc(productId).collection('orders');



  Future<void> createProductOrder(String tenantId, String productId, OrderListModel order) async {
    final ref = _productOrdersRef(tenantId, productId).doc();
    final newOrder = OrderListModel(
      id: ref.id,
      productId: productId,
      buyerId: order.buyerId,
      buyerName: order.buyerName,
      buyerPhone: order.buyerPhone,
      quantity: order.quantity,
      notes: order.notes,
      createdAt: DateTime.now(),
    );
    await ref.set(newOrder.toMap());
  }

  Future<void> deleteProductOrder(String tenantId, String productId, String orderId) async {
    await _productOrdersRef(tenantId, productId).doc(orderId).delete();
  }

  Stream<List<OrderListModel>> getUserOrdersStream(String tenantId, String userId) {
    // Requires composite index on collectionGroup 'orders' 
    // for fields: buyerId (Ascending) and createdAt (Descending)
    return _db.collectionGroup('orders')
        .where('buyerId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          final results = snapshot.docs
              .where((doc) {
                final path = doc.reference.path.toLowerCase();
                final searchPath = 'tenants/${tenantId.toLowerCase()}/';
                return path.contains(searchPath);
              })
              .map((doc) {
                try {
                  return OrderListModel.fromFirestore(doc);
                } catch (e) {
                  debugPrint('Error mapping order ${doc.id}: $e');
                  return null;
                }
              })
              .whereType<OrderListModel>()
              .toList();
          return results;
        });
  }

  Stream<List<OrderListModel>> getProductOrdersStream(String tenantId, String productId) {
    return _productOrdersRef(tenantId, productId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => OrderListModel.fromFirestore(doc))
            .toList());
  }

  // ==================== TASK MANAGEMENT ====================

  CollectionReference<Map<String, dynamic>> _tasksRef(String tenantId) =>
      _db.collection('tenants').doc(tenantId).collection('tasks');

  Stream<List<TaskModel>> getTasksStream(String tenantId) {
    return _tasksRef(tenantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => TaskModel.fromFirestore(doc))
            .toList());
  }

  Future<void> createTask(String tenantId, TaskModel task) async {
    final ref = _tasksRef(tenantId).doc();
    final newTask = TaskModel(
      id: ref.id,
      tenantId: tenantId,
      title: task.title,
      description: task.description,
      status: task.status,
      priority: task.priority,
      creatorId: task.creatorId,
      creatorName: task.creatorName,
      assigneeId: task.assigneeId,
      assigneeName: task.assigneeName,
      deadline: task.deadline,
      createdAt: DateTime.now(),
    );
    await ref.set(newTask.toMap());
  }

  Future<void> updateTask(String tenantId, TaskModel task) async {
    await _tasksRef(tenantId).doc(task.id).update(task.toMap());
  }

  Future<void> deleteTask(String tenantId, String taskId) async {
    await _tasksRef(tenantId).doc(taskId).delete();
  }

  // ==================== FEED ====================

  CollectionReference<Map<String, dynamic>> _feedsRef(String tenantId) =>
      _tenantsRef.doc(tenantId).collection('feeds');

  Stream<List<FeedModel>> getFeedsStream(String tenantId, {String? currentMemberId, int limit = 50}) {
    Query<Map<String, dynamic>> query = _feedsRef(tenantId);
    
    if (currentMemberId != null) {
      // Show approved posts OR current user's pending posts
      query = query.where(Filter.or(
        Filter('status', isEqualTo: 'approved'),
        Filter.and(
          Filter('authorId', isEqualTo: currentMemberId),
          Filter('status', isEqualTo: 'pending'),
        ),
      ));
    } else {
      query = query.where('status', isEqualTo: 'approved');
    }

    return query
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => FeedModel.fromFirestore(doc))
            .toList());
  }

  Stream<List<FeedModel>> getPendingFeedsStream(String tenantId) {
    return _feedsRef(tenantId)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => FeedModel.fromFirestore(doc))
            .toList());
  }

  Future<void> createFeed(String tenantId, FeedModel feed) async {
    // Auto-approve if author is Ketua
    String status = 'pending';
    if (feed.authorRole.toLowerCase() == 'ketua') {
      status = 'approved';
    }
    
    final finalFeed = feed.copyWith(status: status);
    await _feedsRef(tenantId).add(finalFeed.toMap());
  }

  Future<void> approveFeed(String tenantId, String feedId) async {
    await _feedsRef(tenantId).doc(feedId).update({
      'status': 'approved',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rejectFeed(String tenantId, String feedId) async {
    // Just mark as rejected or delete. Let's mark as rejected so it remains in DB but hidden.
    await _feedsRef(tenantId).doc(feedId).update({
      'status': 'rejected',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteFeed(String tenantId, String feedId) async {
    await _feedsRef(tenantId).doc(feedId).delete();
  }

  Future<void> updateFeed(String tenantId, FeedModel feed) async {
    await _feedsRef(tenantId).doc(feed.id).update(feed.toMap());
  }

  Future<void> toggleFeedLike(String tenantId, String feedId, String memberId, bool isLiked) async {
    final docRef = _feedsRef(tenantId).doc(feedId);
    
    if (isLiked) {
      // Unlike
      await docRef.update({
        'likedByMemberIds': FieldValue.arrayRemove([memberId]),
        'likeCount': FieldValue.increment(-1),
      });
    } else {
      // Like
      await docRef.update({
        'likedByMemberIds': FieldValue.arrayUnion([memberId]),
        'likeCount': FieldValue.increment(1),
      });
    }
  }

  // ==================== COMMENTS ====================

  CollectionReference<Map<String, dynamic>> _commentsRef(String tenantId, String feedId) =>
      _feedsRef(tenantId).doc(feedId).collection('comments');

  Stream<List<CommentModel>> getCommentsStream(String tenantId, String feedId) {
    return _commentsRef(tenantId, feedId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => CommentModel.fromFirestore(doc))
            .toList());
  }

  Future<void> addComment(String tenantId, String feedId, CommentModel comment) async {
    // 1. Add comment to subcollection
    await _commentsRef(tenantId, feedId).add(comment.toMap());

    // 2. Update comment count in parent feed document
    await _feedsRef(tenantId).doc(feedId).update({
      'commentCount': FieldValue.increment(1),
      'updatedAt': FieldValue.serverTimestamp(), // Also bump timestamp to keep it fresh
    });
  }

  Future<void> deleteComment(String tenantId, String feedId, String commentId) async {
    await _commentsRef(tenantId, feedId).doc(commentId).delete();
    
    await _feedsRef(tenantId).doc(feedId).update({
      'commentCount': FieldValue.increment(-1),
    });
  }

  // ==================== NOTIFICATION HELPERS ====================

  Future<void> sendTopicNotification({
    required String tenantId,
    required String title,
    required String body,
    required String type,
    Map<String, dynamic>? extraData,
  }) async {
    try {
      final docRef = _db.collection('notifications_queue').doc();
      final data = {
        'topic': 'tenant_$tenantId',
        'notification': {
          'title': title,
          'body': body,
        },
        'data': {
          'type': type,
          'tenantId': tenantId,
          if (extraData != null) ...extraData,
        },
        'createdAt': FieldValue.serverTimestamp(),
      };
      await docRef.set(data);
    } catch (e) {
      debugPrint('Error queuing topic notification: $e');
    }
  }
}

