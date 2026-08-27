import 'package:cloud_firestore/cloud_firestore.dart';

/// Model untuk Gate/Gerbang yang bisa dikuasai oleh Guardian
class GateModel {
  final String id;
  final String tenantId;        // Bank Sampah mana yang menjadi Gate ini
  final String tenantName;      // Nama Bank Sampah (untuk tampilan)
  final double? latitude;       // Koordinat GPS (opsional, untuk peta)
  final double? longitude;
  
  // Guardian Info
  final String? guardianUserId;    // UID Firebase user yang menguasai
  final String? guardianName;      // Nama tampilan Guardian
  final String? guardianTenantId;  // Tenant asal si Guardian (bisa beda dari Gate)
  final List<int> guardianDeckIds; // 5 Card IDs yang dipasang
  final double guardianPower;      // Total power saat ini (sudah termasuk decay)
  final double guardianBasePower;  // Power dasar sebelum decay
  final DateTime? guardianSince;   // Kapan mulai menguasai
  final DateTime? lastFeedAt;      // Terakhir kali "makan" (setor sampah)
  
  // WANTED System
  final bool isWanted;             // Apakah ada bounty di kepala Guardian ini
  
  GateModel({
    required this.id,
    required this.tenantId,
    required this.tenantName,
    this.latitude,
    this.longitude,
    this.guardianUserId,
    this.guardianName,
    this.guardianTenantId,
    this.guardianDeckIds = const [],
    this.guardianPower = 0,
    this.guardianBasePower = 0,
    this.guardianSince,
    this.lastFeedAt,
    this.isWanted = false,
  });

  /// Hitung berapa jam sejak terakhir kali Guardian "makan" (setor sampah)
  double get hoursWithoutFeed {
    if (lastFeedAt == null) return 0;
    return DateTime.now().difference(lastFeedAt!).inMinutes / 60.0;
  }

  /// Hitung power setelah Energy Decay (1% per jam)
  double get currentPowerWithDecay {
    if (guardianUserId == null) return 0;
    final hours = hoursWithoutFeed;
    final decayMultiplier = (1.0 - (hours * 0.01)).clamp(0.0, 1.0);
    return guardianBasePower * decayMultiplier;
  }

  /// Persentase decay saat ini (0.0 - 1.0)
  double get decayPercentage {
    if (guardianBasePower <= 0) return 0;
    return (currentPowerWithDecay / guardianBasePower).clamp(0.0, 1.0);
  }

  /// Hitung berapa hari Guardian sudah berkuasa
  int get daysSinceGuardian {
    if (guardianSince == null) return 0;
    return DateTime.now().difference(guardianSince!).inDays;
  }

  /// Apakah Gate ini kosong (belum ada penjaga)?
  bool get isEmpty => guardianUserId == null;

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'tenantName': tenantName,
      'latitude': latitude,
      'longitude': longitude,
      'guardianUserId': guardianUserId,
      'guardianName': guardianName,
      'guardianTenantId': guardianTenantId,
      'guardianDeckIds': guardianDeckIds,
      'guardianPower': guardianPower,
      'guardianBasePower': guardianBasePower,
      'guardianSince': guardianSince != null ? Timestamp.fromDate(guardianSince!) : null,
      'lastFeedAt': lastFeedAt != null ? Timestamp.fromDate(lastFeedAt!) : null,
      'isWanted': isWanted,
    };
  }

  factory GateModel.fromMap(String id, Map<String, dynamic> map) {
    return GateModel(
      id: id,
      tenantId: map['tenantId'] ?? '',
      tenantName: map['tenantName'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      guardianUserId: map['guardianUserId'],
      guardianName: map['guardianName'],
      guardianTenantId: map['guardianTenantId'],
      guardianDeckIds: List<int>.from(map['guardianDeckIds'] ?? []),
      guardianPower: (map['guardianPower'] as num?)?.toDouble() ?? 0,
      guardianBasePower: (map['guardianBasePower'] as num?)?.toDouble() ?? 0,
      guardianSince: (map['guardianSince'] as Timestamp?)?.toDate(),
      lastFeedAt: (map['lastFeedAt'] as Timestamp?)?.toDate(),
      isWanted: map['isWanted'] ?? false,
    );
  }

  /// Copy with untuk update partial
  GateModel copyWith({
    String? guardianUserId,
    String? guardianName,
    String? guardianTenantId,
    List<int>? guardianDeckIds,
    double? guardianPower,
    double? guardianBasePower,
    DateTime? guardianSince,
    DateTime? lastFeedAt,
    bool? isWanted,
  }) {
    return GateModel(
      id: id,
      tenantId: tenantId,
      tenantName: tenantName,
      latitude: latitude,
      longitude: longitude,
      guardianUserId: guardianUserId ?? this.guardianUserId,
      guardianName: guardianName ?? this.guardianName,
      guardianTenantId: guardianTenantId ?? this.guardianTenantId,
      guardianDeckIds: guardianDeckIds ?? this.guardianDeckIds,
      guardianPower: guardianPower ?? this.guardianPower,
      guardianBasePower: guardianBasePower ?? this.guardianBasePower,
      guardianSince: guardianSince ?? this.guardianSince,
      lastFeedAt: lastFeedAt ?? this.lastFeedAt,
      isWanted: isWanted ?? this.isWanted,
    );
  }
}
