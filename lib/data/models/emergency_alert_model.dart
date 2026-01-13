import 'package:cloud_firestore/cloud_firestore.dart';

enum AlertStatus { active, resolved }

class EmergencyAlertModel {
  final String id;
  final String senderId;
  final String senderName;
  final String senderPhone;
  final double latitude;
  final double longitude;
  final String? message;
  final AlertStatus status;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final String? resolvedBy;

  EmergencyAlertModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.senderPhone,
    required this.latitude,
    required this.longitude,
    this.message,
    this.status = AlertStatus.active,
    required this.createdAt,
    this.resolvedAt,
    this.resolvedBy,
  });

  factory EmergencyAlertModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return EmergencyAlertModel(
      id: doc.id,
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? '',
      senderPhone: data['senderPhone'] ?? '',
      latitude: (data['latitude'] ?? 0).toDouble(),
      longitude: (data['longitude'] ?? 0).toDouble(),
      message: data['message'],
      status: AlertStatus.values.firstWhere(
        (s) => s.name == data['status'],
        orElse: () => AlertStatus.active,
      ),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      resolvedAt: (data['resolvedAt'] as Timestamp?)?.toDate(),
      resolvedBy: data['resolvedBy'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'senderName': senderName,
      'senderPhone': senderPhone,
      'latitude': latitude,
      'longitude': longitude,
      'message': message,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'resolvedAt': resolvedAt != null ? Timestamp.fromDate(resolvedAt!) : null,
      'resolvedBy': resolvedBy,
    };
  }

  EmergencyAlertModel copyWith({
    String? id,
    String? senderId,
    String? senderName,
    String? senderPhone,
    double? latitude,
    double? longitude,
    String? message,
    AlertStatus? status,
    DateTime? createdAt,
    DateTime? resolvedAt,
    String? resolvedBy,
  }) {
    return EmergencyAlertModel(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      senderPhone: senderPhone ?? this.senderPhone,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      message: message ?? this.message,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      resolvedAt: resolvedAt ?? this.resolvedAt,
      resolvedBy: resolvedBy ?? this.resolvedBy,
    );
  }

  String get mapsUrl => 'https://www.google.com/maps?q=$latitude,$longitude';
}
