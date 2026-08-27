import 'package:cloud_firestore/cloud_firestore.dart';

class ImportantContactModel {
  final String id;
  final String name;
  final String number;
  final String description;
  final DateTime createdAt;

  ImportantContactModel({
    required this.id,
    required this.name,
    required this.number,
    required this.description,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'number': number,
      'description': description,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory ImportantContactModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ImportantContactModel(
      id: doc.id,
      name: data['name'] ?? '',
      number: data['number'] ?? '',
      description: data['description'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
