import 'package:cloud_firestore/cloud_firestore.dart';

class BroadcastModel {
  final String id;
  final String title;
  final String body;
  final String senderId;
  final String senderName;
  final String targetRole; // 'all', 'anggota', 'admin', 'ketua', 'bendahara'
  final String? attachmentUrl;
  final String? attachmentType; // 'image', 'pdf'
  final DateTime createdAt;
  final List<String> dismissedBy; // List of userIds who dismissed this announcement
  final List<String> readBy; // List of memberIds who have read this announcement

  BroadcastModel({
    this.id = '',
    required this.title,
    required this.body,
    required this.senderId,
    required this.senderName,
    this.targetRole = 'all',
    this.attachmentUrl,
    this.attachmentType,
    required this.createdAt,
    this.dismissedBy = const [],
    this.readBy = const [],
  });

  factory BroadcastModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BroadcastModel(
      id: doc.id,
      title: data['title'] ?? '',
      body: data['body'] ?? '',
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? '',
      targetRole: data['targetRole'] ?? 'all',
      attachmentUrl: data['attachmentUrl'],
      attachmentType: data['attachmentType'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      dismissedBy: List<String>.from(data['dismissedBy'] ?? []),
      readBy: List<String>.from(data['readBy'] ?? []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'body': body,
      'senderId': senderId,
      'senderName': senderName,
      'targetRole': targetRole,
      'attachmentUrl': attachmentUrl,
      'attachmentType': attachmentType,
      'createdAt': Timestamp.fromDate(createdAt),
      'dismissedBy': dismissedBy,
      'readBy': readBy,
    };
  }
}
