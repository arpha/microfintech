import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class MemberModel extends Equatable {
  final String id;
  final String name;
  final String? phone;
  final String? address;
  final String tenantId;
  final String? linkedUserId; // Link to UserModel (registered user account)
  final DateTime joinedAt;
  final bool isActive;
  final double totalContributions;
  final int missedContributions;

  final double? customContributionAmount; // For special cases (PHK, relief)

  const MemberModel({
    required this.id,
    required this.name,
    this.phone,
    this.address,
    required this.tenantId,
    this.linkedUserId,
    required this.joinedAt,
    this.isActive = true,
    this.totalContributions = 0,
    this.missedContributions = 0,
    this.customContributionAmount,
  });

  factory MemberModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MemberModel(
      id: doc.id,
      name: data['name'] ?? '',
      phone: data['phone'],
      address: data['address'],
      tenantId: data['tenantId'] ?? '',
      linkedUserId: data['linkedUserId'],
      joinedAt: (data['joinedAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
      totalContributions: (data['totalContributions'] ?? 0).toDouble(),
      missedContributions: data['missedContributions'] ?? 0,
      customContributionAmount: data['customContributionAmount']?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'address': address,
      'tenantId': tenantId,
      'linkedUserId': linkedUserId,
      'joinedAt': Timestamp.fromDate(joinedAt),
      'isActive': isActive,
      'totalContributions': totalContributions,
      'missedContributions': missedContributions,
      'customContributionAmount': customContributionAmount,
    };
  }

  MemberModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? address,
    String? tenantId,
    String? linkedUserId,
    DateTime? joinedAt,
    bool? isActive,
    double? totalContributions,
    int? missedContributions,
    double? customContributionAmount,
  }) {
    return MemberModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      tenantId: tenantId ?? this.tenantId,
      linkedUserId: linkedUserId ?? this.linkedUserId,
      joinedAt: joinedAt ?? this.joinedAt,
      isActive: isActive ?? this.isActive,
      totalContributions: totalContributions ?? this.totalContributions,
      missedContributions: missedContributions ?? this.missedContributions,
      customContributionAmount: customContributionAmount ?? this.customContributionAmount,
    );
  }

  bool get hasLinkedUser => linkedUserId != null;

  @override
  List<Object?> get props => [
        id, name, phone, address, tenantId, linkedUserId,
        joinedAt, isActive, totalContributions, missedContributions,
        customContributionAmount,
      ];
}
