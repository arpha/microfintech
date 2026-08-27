import 'package:cloud_firestore/cloud_firestore.dart';

enum WasteChallengeStatus { active, completed, expired }

class WasteChallengeModel {
  final String id;
  final String title;
  final String description;
  final double targetKg;
  final double currentKg;
  final DateTime startDate;
  final DateTime endDate;
  final String rewardInfo;
  final WasteChallengeStatus status;
  final String createdBy;
  final DateTime createdAt;

  WasteChallengeModel({
    required this.id,
    required this.title,
    required this.description,
    required this.targetKg,
    required this.currentKg,
    required this.startDate,
    required this.endDate,
    required this.rewardInfo,
    required this.status,
    required this.createdBy,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'targetKg': targetKg,
      'currentKg': currentKg,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'rewardInfo': rewardInfo,
      'status': status.name,
      'createdBy': createdBy,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory WasteChallengeModel.fromMap(String id, Map<String, dynamic> map) {
    return WasteChallengeModel(
      id: id,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      targetKg: (map['targetKg'] ?? 0).toDouble(),
      currentKg: (map['currentKg'] ?? 0).toDouble(),
      startDate: (map['startDate'] as Timestamp).toDate(),
      endDate: (map['endDate'] as Timestamp).toDate(),
      rewardInfo: map['rewardInfo'] ?? '',
      status: WasteChallengeStatus.values.firstWhere(
        (e) => e.name == (map['status'] ?? 'active'),
        orElse: () => WasteChallengeStatus.active,
      ),
      createdBy: map['createdBy'] ?? '',
      createdAt: (map['createdAt'] as Timestamp).toDate(),
    );
  }

  double get progress => (currentKg / targetKg).clamp(0.0, 1.0);
  bool get isCompleted => currentKg >= targetKg;
  int get daysLeft => endDate.difference(DateTime.now()).inDays;
}
