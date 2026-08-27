import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class TenantModel extends Equatable {
  final String id;
  final String name;
  final String? logo;
  final String createdBy;
  final DateTime createdAt;
  final TenantConfig config;
  final bool isPremium;
  final DateTime? premiumStartDate;
  final DateTime? premiumEndDate;
  final String? premiumPackage;
  final bool isAutoRenewing;

  const TenantModel({
    required this.id,
    required this.name,
    this.logo,
    required this.createdBy,
    required this.createdAt,
    required this.config,
    this.isPremium = false,
    this.premiumStartDate,
    this.premiumEndDate,
    this.premiumPackage,
    this.isAutoRenewing = false,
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
      isPremium: data['isPremium'] ?? false,
      premiumStartDate: data['premiumStartDate'] != null 
          ? (data['premiumStartDate'] as Timestamp).toDate() 
          : null,
      premiumEndDate: data['premiumEndDate'] != null 
          ? (data['premiumEndDate'] as Timestamp).toDate() 
          : null,
      premiumPackage: data['premiumPackage'],
      isAutoRenewing: data['isAutoRenewing'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'logo': logo,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
      'config': config.toMap(),
      'isPremium': isPremium,
      'premiumStartDate': premiumStartDate != null ? Timestamp.fromDate(premiumStartDate!) : null,
      'premiumEndDate': premiumEndDate != null ? Timestamp.fromDate(premiumEndDate!) : null,
      'premiumPackage': premiumPackage,
      'isAutoRenewing': isAutoRenewing,
    };
  }

  TenantModel copyWith({
    String? id,
    String? name,
    String? logo,
    String? createdBy,
    DateTime? createdAt,
    TenantConfig? config,
    bool? isPremium,
    DateTime? premiumStartDate,
    DateTime? premiumEndDate,
    String? premiumPackage,
    bool? isAutoRenewing,
  }) {
    return TenantModel(
      id: id ?? this.id,
      name: name ?? this.name,
      logo: logo ?? this.logo,
      createdBy: createdBy ?? this.createdBy,
      createdAt: createdAt ?? this.createdAt,
      config: config ?? this.config,
      isPremium: isPremium ?? this.isPremium,
      premiumStartDate: premiumStartDate ?? this.premiumStartDate,
      premiumEndDate: premiumEndDate ?? this.premiumEndDate,
      premiumPackage: premiumPackage ?? this.premiumPackage,
      isAutoRenewing: isAutoRenewing ?? this.isAutoRenewing,
    );
  }

  bool get isPremiumActive {
    if (!isPremium) return false;
    if (premiumEndDate == null) return true;
    return DateTime.now().isBefore(premiumEndDate!);
  }

  @override
  List<Object?> get props => [
        id, 
        name, 
        logo, 
        createdBy, 
        createdAt, 
        config,
        isPremium,
        premiumStartDate,
        premiumEndDate,
        premiumPackage,
        isAutoRenewing,
      ];
}

class TenantConfig extends Equatable {
  final double contributionAmount;
  final String contributionFrequency; // 'weekly', 'monthly'
  final int contributionDueDay; // 1-31 for monthly, 1-7 for weekly
  final int? contributionDueMonth; // 1-12 for yearly
  final double? latePenaltyAmount;
  final bool hasArisan;
  
  // Bank account info for payment
  final String? bankName;
  final String? bankAccountNo;
  final String? bankAccountName;
  
  // Unique code counter for contributions
  final int uniqueCodeCounter;
  
  const TenantConfig({
    required this.contributionAmount,
    required this.contributionFrequency,
    required this.contributionDueDay,
    this.contributionDueMonth,
    this.latePenaltyAmount,
    this.hasArisan = true,
    this.bankName,
    this.bankAccountNo,
    this.bankAccountName,
    this.uniqueCodeCounter = 0,
  });

  factory TenantConfig.fromMap(Map<String, dynamic> map) {
    return TenantConfig(
      contributionAmount: (map['contributionAmount'] ?? 0).toDouble(),
      contributionFrequency: map['contributionFrequency'] ?? 'monthly',
      contributionDueDay: map['contributionDueDay'] ?? 1,
      contributionDueMonth: map['contributionDueMonth'],
      latePenaltyAmount: map['latePenaltyAmount']?.toDouble(),
      hasArisan: map['hasArisan'] ?? true,
      bankName: map['bankName'],
      bankAccountNo: map['bankAccountNo'],
      bankAccountName: map['bankAccountName'],
      uniqueCodeCounter: map['uniqueCodeCounter'] ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'contributionAmount': contributionAmount,
      'contributionFrequency': contributionFrequency,
      'contributionDueDay': contributionDueDay,
      'contributionDueMonth': contributionDueMonth,
      'latePenaltyAmount': latePenaltyAmount,
      'hasArisan': hasArisan,
      'bankName': bankName,
      'bankAccountNo': bankAccountNo,
      'bankAccountName': bankAccountName,
      'uniqueCodeCounter': uniqueCodeCounter,
    };
  }
  
  TenantConfig copyWith({
    double? contributionAmount,
    String? contributionFrequency,
    int? contributionDueDay,
    int? contributionDueMonth,
    double? latePenaltyAmount,
    bool? hasArisan,
    String? bankName,
    String? bankAccountNo,
    String? bankAccountName,
    int? uniqueCodeCounter,
  }) {
    return TenantConfig(
      contributionAmount: contributionAmount ?? this.contributionAmount,
      contributionFrequency: contributionFrequency ?? this.contributionFrequency,
      contributionDueDay: contributionDueDay ?? this.contributionDueDay,
      contributionDueMonth: contributionDueMonth ?? this.contributionDueMonth,
      latePenaltyAmount: latePenaltyAmount ?? this.latePenaltyAmount,
      hasArisan: hasArisan ?? this.hasArisan,
      bankName: bankName ?? this.bankName,
      bankAccountNo: bankAccountNo ?? this.bankAccountNo,
      bankAccountName: bankAccountName ?? this.bankAccountName,
      uniqueCodeCounter: uniqueCodeCounter ?? this.uniqueCodeCounter,
    );
  }

  @override
  List<Object?> get props => [
        contributionAmount,
        contributionFrequency,
        contributionDueDay,
        contributionDueMonth,
        latePenaltyAmount,
        hasArisan,
        bankName,
        bankAccountNo,
        bankAccountName,
        uniqueCodeCounter,
      ];
}
