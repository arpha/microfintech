import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class LoyaltyPointModel extends Equatable {
  final String id;
  final int points;
  final String category;
  final String description;
  final DateTime createdAt;
  final DateTime expiredAt;

  const LoyaltyPointModel({
    required this.id,
    required this.points,
    required this.category,
    required this.description,
    required this.createdAt,
    required this.expiredAt,
  });

  factory LoyaltyPointModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LoyaltyPointModel(
      id: doc.id,
      points: data['points'] ?? 0,
      category: data['category'] ?? '',
      description: data['description'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      expiredAt: (data['expiredAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'points': points,
      'category': category,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiredAt': Timestamp.fromDate(expiredAt),
    };
  }

  bool get isExpired => DateTime.now().isAfter(expiredAt);

  @override
  List<Object?> get props => [id, points, category, description, createdAt, expiredAt];
}
