import 'package:cloud_firestore/cloud_firestore.dart';

enum AuditAction {
  deleteContribution,
  rollbackContribution,
  approvePayment,
  rejectPayment,
  approveMember,
  rejectMember,
}

class AuditLogModel {
  final String id;
  final String tenantId;
  final AuditAction action;
  final String targetType; // 'contribution', 'member', etc.
  final String targetId;
  final String? targetName; // e.g., member name for context
  final String reason;
  final String adminId;
  final String adminName;
  final DateTime createdAt;

  AuditLogModel({
    required this.id,
    required this.tenantId,
    required this.action,
    required this.targetType,
    required this.targetId,
    this.targetName,
    required this.reason,
    required this.adminId,
    required this.adminName,
    required this.createdAt,
  });

  factory AuditLogModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AuditLogModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      action: AuditAction.values.firstWhere(
        (e) => e.name == data['action'],
        orElse: () => AuditAction.deleteContribution,
      ),
      targetType: data['targetType'] ?? '',
      targetId: data['targetId'] ?? '',
      targetName: data['targetName'],
      reason: data['reason'] ?? '',
      adminId: data['adminId'] ?? '',
      adminName: data['adminName'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'action': action.name,
      'targetType': targetType,
      'targetId': targetId,
      'targetName': targetName,
      'reason': reason,
      'adminId': adminId,
      'adminName': adminName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  String get actionLabel {
    switch (action) {
      case AuditAction.deleteContribution:
        return 'Hapus Tagihan';
      case AuditAction.rollbackContribution:
        return 'Batalkan Verifikasi';
      case AuditAction.approvePayment:
        return 'Verifikasi Pembayaran';
      case AuditAction.rejectPayment:
        return 'Tolak Pembayaran';
      case AuditAction.approveMember:
        return 'Terima Anggota';
      case AuditAction.rejectMember:
        return 'Tolak Anggota';
    }
  }
}
