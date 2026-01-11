import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum UserRole { superadmin, ketua, bendahara, anggota }
enum UserStatus { active, pending, rejected }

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
  final DateTime createdAt;
  final bool isActive;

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
    required this.createdAt,
    this.isActive = true,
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
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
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
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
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
    );
  }

  bool get isKetua => role == UserRole.ketua;
  bool get isBendahara => role == UserRole.bendahara;
  bool get isAdmin => role == UserRole.ketua || role == UserRole.bendahara;
  bool get isMember => role == UserRole.anggota;
  bool get isPending => status == UserStatus.pending;
  bool get isApproved => status == UserStatus.active;

  @override
  List<Object?> get props => [
        id, email, name, phone, photoUrl, tenantId,
        role, status, linkedMemberId, createdAt, isActive,
      ];
}
