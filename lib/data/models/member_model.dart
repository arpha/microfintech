import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum MemberContributionType { mandatory, voluntary }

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
  final int points;
  final int stars;
  final int paymentPointsCount;
  final int pollPointsCount;
  final int eventPointsCount;
  final int announcementPointsCount;
  final String? photoUrl;

  final double? customContributionAmount; // For special cases (PHK, relief)
  
  // For members without linked user - contribution type stored here
  final MemberContributionType contributionType;
  final String? headMemberId; // For voluntary/participant members

  // Premium subscription fields
  final bool isPremium;
  final DateTime? premiumStartDate;
  final DateTime? premiumEndDate;
  final double totalWasteWeight;
  final String? premiumPackage; // 'monthly' | 'yearly'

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
    this.points = 0,
    this.stars = 0,
    this.paymentPointsCount = 0,
    this.pollPointsCount = 0,
    this.eventPointsCount = 0,
    this.announcementPointsCount = 0,
    this.photoUrl,
    this.customContributionAmount,
    this.contributionType = MemberContributionType.mandatory,
    this.headMemberId,
    this.isPremium = false,
    this.premiumStartDate,
    this.premiumEndDate,
    this.premiumPackage,
    this.totalWasteWeight = 0,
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
      points: data['points'] ?? 0,
      stars: data['stars'] ?? 0,
      paymentPointsCount: data['paymentPointsCount'] ?? 0,
      pollPointsCount: data['pollPointsCount'] ?? 0,
      eventPointsCount: data['eventPointsCount'] ?? 0,
      announcementPointsCount: data['announcementPointsCount'] ?? 0,
      photoUrl: data['photoUrl'],
      customContributionAmount: data['customContributionAmount']?.toDouble(),
      contributionType: data['contributionType'] == 'voluntary' 
          ? MemberContributionType.voluntary 
          : MemberContributionType.mandatory,
      headMemberId: data['headMemberId'],
      isPremium: data['isPremium'] ?? false,
      premiumStartDate: (data['premiumStartDate'] as Timestamp?)?.toDate(),
      premiumEndDate: (data['premiumEndDate'] as Timestamp?)?.toDate(),
      totalWasteWeight: (data['totalWasteWeight'] ?? 0).toDouble(),
      premiumPackage: data['premiumPackage'],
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
      'points': points,
      'stars': stars,
      'paymentPointsCount': paymentPointsCount,
      'pollPointsCount': pollPointsCount,
      'eventPointsCount': eventPointsCount,
      'announcementPointsCount': announcementPointsCount,
      'photoUrl': photoUrl,
      'customContributionAmount': customContributionAmount,
      'contributionType': contributionType.name,
      'headMemberId': headMemberId,
      'isPremium': isPremium,
      'premiumStartDate': premiumStartDate != null 
          ? Timestamp.fromDate(premiumStartDate!) 
          : null,
      'premiumEndDate': premiumEndDate != null 
          ? Timestamp.fromDate(premiumEndDate!) 
          : null,
      'totalWasteWeight': totalWasteWeight,
      'premiumPackage': premiumPackage,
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
    int? points,
    int? stars,
    int? paymentPointsCount,
    int? pollPointsCount,
    int? eventPointsCount,
    int? announcementPointsCount,
    String? photoUrl,
    double? customContributionAmount,
    MemberContributionType? contributionType,
    bool? isPremium,
    DateTime? premiumStartDate,
    DateTime? premiumEndDate,
    String? premiumPackage,
    String? headMemberId,
    double? totalWasteWeight,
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
      points: points ?? this.points,
      stars: stars ?? this.stars,
      paymentPointsCount: paymentPointsCount ?? this.paymentPointsCount,
      pollPointsCount: pollPointsCount ?? this.pollPointsCount,
      eventPointsCount: eventPointsCount ?? this.eventPointsCount,
      announcementPointsCount: announcementPointsCount ?? this.announcementPointsCount,
      photoUrl: photoUrl ?? this.photoUrl,
      customContributionAmount: customContributionAmount ?? this.customContributionAmount,
      contributionType: contributionType ?? this.contributionType,
      headMemberId: headMemberId ?? this.headMemberId,
      isPremium: isPremium ?? this.isPremium,
      premiumStartDate: premiumStartDate ?? this.premiumStartDate,
      premiumEndDate: premiumEndDate ?? this.premiumEndDate,
      premiumPackage: premiumPackage ?? this.premiumPackage,
      totalWasteWeight: totalWasteWeight ?? this.totalWasteWeight,
    );
  }

  bool get hasLinkedUser => linkedUserId != null;
  bool get isParticipant => contributionType == MemberContributionType.voluntary;

  String get loyaltyBadge {
    if (points >= 351) return 'Anggota Paling Aktif';
    if (points >= 151) return 'Anggota Sangat Aktif';
    if (points >= 50) return 'Anggota Aktif';
    return 'Anggota Baru';
  }

  String get nextBadgeName {
    if (points >= 351) return 'Maksimal';
    if (points >= 151) return 'Anggota Paling Aktif';
    if (points >= 50) return 'Anggota Sangat Aktif';
    return 'Anggota Baru';
  }

  int get nextBadgeMinPoints {
    if (points >= 351) return 600;
    if (points >= 151) return 351;
    if (points >= 50) return 151;
    return 50;
  }

  int get currentBadgeMinPoints {
    if (points >= 351) return 351;
    if (points >= 151) return 151;
    if (points >= 50) return 50;
    return 0;
  }

  double get progressToNextBadge {
    if (points >= 600) return 1.0;
    int min = currentBadgeMinPoints;
    int max = nextBadgeMinPoints;
    if (max == min) return 1.0;
    return ((points - min) / (max - min)).clamp(0.0, 1.0);
  }

  // Check if premium is currently active
  bool get isPremiumActive {
    if (!isPremium) return false;
    if (premiumEndDate == null) return true; // Lifetime premium
    return DateTime.now().isBefore(premiumEndDate!);
  }

  @override
  List<Object?> get props => [
        id, name, phone, address, tenantId, linkedUserId,
        joinedAt, isActive, totalContributions, missedContributions,
        points, stars, paymentPointsCount, pollPointsCount, 
        eventPointsCount, announcementPointsCount,
        customContributionAmount, contributionType, headMemberId, photoUrl,
        isPremium, premiumStartDate, premiumEndDate, premiumPackage,
        totalWasteWeight,
      ];
}
