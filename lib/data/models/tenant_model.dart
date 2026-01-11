import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class TenantModel extends Equatable {
  final String id;
  final String name;
  final String? logo;
  final String createdBy;
  final DateTime createdAt;
  final TenantConfig config;

  const TenantModel({
    required this.id,
    required this.name,
    this.logo,
    required this.createdBy,
    required this.createdAt,
    required this.config,
  });

  factory TenantModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TenantModel(
      id: doc.id,
      name: data['name'] ?? '',
      logo: data['logo'],
      createdBy: data['createdBy'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      config: TenantConfig.fromMap(data['config'] ?? {}),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'logo': logo,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'config': config.toMap(),
    };
  }

  @override
  List<Object?> get props => [id, name, logo, createdBy, createdAt, config];
}

class TenantConfig extends Equatable {
  final double contributionAmount;
  final String contributionFrequency; // 'weekly', 'monthly'
  final int contributionDueDay; // 1-31 for monthly, 1-7 for weekly
  final double? latePenaltyAmount;
  final bool hasArisan;

  const TenantConfig({
    required this.contributionAmount,
    required this.contributionFrequency,
    required this.contributionDueDay,
    this.latePenaltyAmount,
    this.hasArisan = true,
  });

  factory TenantConfig.fromMap(Map<String, dynamic> map) {
    return TenantConfig(
      contributionAmount: (map['contributionAmount'] ?? 0).toDouble(),
      contributionFrequency: map['contributionFrequency'] ?? 'monthly',
      contributionDueDay: map['contributionDueDay'] ?? 1,
      latePenaltyAmount: map['latePenaltyAmount']?.toDouble(),
      hasArisan: map['hasArisan'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'contributionAmount': contributionAmount,
      'contributionFrequency': contributionFrequency,
      'contributionDueDay': contributionDueDay,
      'latePenaltyAmount': latePenaltyAmount,
      'hasArisan': hasArisan,
    };
  }

  @override
  List<Object?> get props => [
        contributionAmount,
        contributionFrequency,
        contributionDueDay,
        latePenaltyAmount,
        hasArisan,
      ];
}
