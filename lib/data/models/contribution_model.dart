import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum ContributionStatus { pending, paid, late, missed }

class ContributionModel extends Equatable {
  final String id;
  final String memberId;
  final String memberName;
  final String tenantId;
  final double amount;
  final double? penaltyAmount;
  final DateTime periodDate; // The month/week this contribution is for
  final DateTime dueDate;
  final DateTime? paidAt;
  final ContributionStatus status;
  final String? notes;

  const ContributionModel({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.tenantId,
    required this.amount,
    this.penaltyAmount,
    required this.periodDate,
    required this.dueDate,
    this.paidAt,
    required this.status,
    this.notes,
  });

  double get totalAmount => amount + (penaltyAmount ?? 0);

  bool get isPaid => status == ContributionStatus.paid;
  bool get isOverdue => status == ContributionStatus.late || status == ContributionStatus.missed;

  factory ContributionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ContributionModel(
      id: doc.id,
      memberId: data['memberId'] ?? '',
      memberName: data['memberName'] ?? '',
      tenantId: data['tenantId'] ?? '',
      amount: (data['amount'] ?? 0).toDouble(),
      penaltyAmount: data['penaltyAmount']?.toDouble(),
      periodDate: (data['periodDate'] as Timestamp).toDate(),
      dueDate: (data['dueDate'] as Timestamp).toDate(),
      paidAt: data['paidAt'] != null
          ? (data['paidAt'] as Timestamp).toDate()
          : null,
      status: ContributionStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ContributionStatus.pending,
      ),
      notes: data['notes'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'memberId': memberId,
      'memberName': memberName,
      'tenantId': tenantId,
      'amount': amount,
      'penaltyAmount': penaltyAmount,
      'periodDate': Timestamp.fromDate(periodDate),
      'dueDate': Timestamp.fromDate(dueDate),
      'paidAt': paidAt != null ? Timestamp.fromDate(paidAt!) : null,
      'status': status.name,
      'notes': notes,
    };
  }

  ContributionModel copyWith({
    String? id,
    String? memberId,
    String? memberName,
    String? tenantId,
    double? amount,
    double? penaltyAmount,
    DateTime? periodDate,
    DateTime? dueDate,
    DateTime? paidAt,
    ContributionStatus? status,
    String? notes,
  }) {
    return ContributionModel(
      id: id ?? this.id,
      memberId: memberId ?? this.memberId,
      memberName: memberName ?? this.memberName,
      tenantId: tenantId ?? this.tenantId,
      amount: amount ?? this.amount,
      penaltyAmount: penaltyAmount ?? this.penaltyAmount,
      periodDate: periodDate ?? this.periodDate,
      dueDate: dueDate ?? this.dueDate,
      paidAt: paidAt ?? this.paidAt,
      status: status ?? this.status,
      notes: notes ?? this.notes,
    );
  }

  @override
  List<Object?> get props => [
        id,
        memberId,
        memberName,
        tenantId,
        amount,
        penaltyAmount,
        periodDate,
        dueDate,
        paidAt,
        status,
        notes,
      ];
}
