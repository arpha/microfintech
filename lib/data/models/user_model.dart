import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum UserRole { superadmin, admin, ketua, bendahara, anggota }
enum UserStatus { active, pending, rejected }
enum UserContributionType { mandatory, voluntary }

class UserModel extends Equatable {
  final String id;
  final String email;
  final String name;
  final String? phone;
  final String? photoUrl;
  final String tenantId;
  final UserRole role;
  final UserStatus status;
  final String? linkedMemberId; // Link to MemberModel
  final double totalWasteWeight;
  final DateTime createdAt;
  final bool isActive;
  
  // New Fields for Participant Feature
  final UserContributionType contributionType;
  final String? requestNote; // Catatan saat request join
  final String? householdHeadId; // ID Member (Wajib Tagih) yang menaungi user ini

  // Premium Fields
  final bool isPremium;
  final DateTime? premiumStartDate;
  final DateTime? premiumEndDate;
  final String? premiumPackage;

  const UserModel({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.photoUrl,
    required this.tenantId,
    required this.role,
    this.status = UserStatus.active,
    this.linkedMemberId,
    this.totalWasteWeight = 0.0,
    required this.createdAt,
    this.isActive = true,
    this.contributionType = UserContributionType.mandatory,
    this.requestNote,
    this.householdHeadId,
    this.isPremium = false,
    this.premiumStartDate,
    this.premiumEndDate,
    this.premiumPackage,
  });

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      id: doc.id,
      email: data['email'] ?? '',
      name: data['name'] ?? '',
      phone: data['phone'],
      photoUrl: data['photoUrl'],
      tenantId: data['tenantId'] ?? '',
      role: UserRole.values.firstWhere(
        (e) => e.name == data['role'],
        orElse: () => UserRole.anggota,
      ),
      status: UserStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => UserStatus.active,
      ),
      linkedMemberId: data['linkedMemberId'],
      totalWasteWeight: (data['totalWasteWeight'] ?? 0).toDouble(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
      contributionType: UserContributionType.values.firstWhere(
        (e) => e.name == data['contributionType'],
        orElse: () => UserContributionType.mandatory,
      ),
      requestNote: data['requestNote'],
      householdHeadId: data['householdHeadId'],
      isPremium: data['isPremium'] ?? false,
      premiumStartDate: data['premiumStartDate'] != null 
          ? (data['premiumStartDate'] as Timestamp).toDate() 
          : null,
      premiumEndDate: data['premiumEndDate'] != null 
          ? (data['premiumEndDate'] as Timestamp).toDate() 
          : null,
      premiumPackage: data['premiumPackage'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'name': name,
      'phone': phone,
      'photoUrl': photoUrl,
      'tenantId': tenantId,
      'role': role.name,
      'status': status.name,
      'linkedMemberId': linkedMemberId,
      'totalWasteWeight': totalWasteWeight,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
      'contributionType': contributionType.name,
      'requestNote': requestNote,
      'householdHeadId': householdHeadId,
      'isPremium': isPremium,
      'premiumStartDate': premiumStartDate != null ? Timestamp.fromDate(premiumStartDate!) : null,
      'premiumEndDate': premiumEndDate != null ? Timestamp.fromDate(premiumEndDate!) : null,
      'premiumPackage': premiumPackage,
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? name,
    String? phone,
    String? photoUrl,
    String? tenantId,
    UserRole? role,
    UserStatus? status,
    String? linkedMemberId,
    DateTime? createdAt,
    bool? isActive,
    UserContributionType? contributionType,
    String? requestNote,
    String? householdHeadId,
    bool? isPremium,
    DateTime? premiumStartDate,
    DateTime? premiumEndDate,
    String? premiumPackage,
    double? totalWasteWeight,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      photoUrl: photoUrl ?? this.photoUrl,
      tenantId: tenantId ?? this.tenantId,
      role: role ?? this.role,
      status: status ?? this.status,
      linkedMemberId: linkedMemberId ?? this.linkedMemberId,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
      contributionType: contributionType ?? this.contributionType,
      requestNote: requestNote ?? this.requestNote,
      householdHeadId: householdHeadId ?? this.householdHeadId,
      isPremium: isPremium ?? this.isPremium,
      premiumStartDate: premiumStartDate ?? this.premiumStartDate,
      premiumEndDate: premiumEndDate ?? this.premiumEndDate,
      premiumPackage: premiumPackage ?? this.premiumPackage,
      totalWasteWeight: totalWasteWeight ?? this.totalWasteWeight,
    );
  }

  bool get isKetua => role == UserRole.ketua;
  bool get isBendahara => role == UserRole.bendahara;
  bool get isAdmin => role == UserRole.superadmin || role == UserRole.admin || role == UserRole.ketua || role == UserRole.bendahara;
  bool get isMember => role == UserRole.anggota;
  bool get isPending => status == UserStatus.pending;
  bool get isApproved => role == UserRole.superadmin || status == UserStatus.active;
  bool get isMandatory => contributionType == UserContributionType.mandatory;

  bool get isPremiumActive {
    if (!isPremium) return false;
    if (premiumEndDate == null) return true;
    return DateTime.now().isBefore(premiumEndDate!);
  }
  
  String get roleName {
     switch(role) {
       case UserRole.superadmin: return 'Super Admin';
       case UserRole.admin: return 'Admin';
       case UserRole.ketua: return 'Ketua';
       case UserRole.bendahara: return 'Bendahara';
       case UserRole.anggota: return 'Anggota';
     }
  }

  @override
  List<Object?> get props => [
        id, email, name, phone, photoUrl, tenantId,
        role, status, linkedMemberId, createdAt, isActive,
        contributionType, requestNote, householdHeadId,
        isPremium, premiumStartDate, premiumEndDate, premiumPackage,
        totalWasteWeight,
      ];
}
