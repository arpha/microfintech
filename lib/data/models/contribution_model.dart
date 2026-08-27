import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'transaction_model.dart';

enum ContributionStatus { pending, submitted, paid, rejected, late, missed }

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
  final PaymentMethod paymentMethod;
  
  // Payment verification fields
  final int uniqueCode;              // Unique code for tracking (001, 002, etc)
  final String? paymentProofUrl;     // URL of uploaded payment proof
  final DateTime? submittedAt;       // When member submitted payment
  final String? verifiedBy;          // Admin ID who verified
  final String? rejectReason;        // Reason for rejection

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
    this.paymentMethod = PaymentMethod.manual,
    this.uniqueCode = 0,
    this.paymentProofUrl,
    this.submittedAt,
    this.verifiedBy,
    this.rejectReason,
  });

  double get totalAmount => amount + (penaltyAmount ?? 0);
  
  // Total without unique code (Unique code is eliminated as requested)
  double get paymentAmount => totalAmount;

  bool get isPaid => status == ContributionStatus.paid;
  bool get isOverdue => status == ContributionStatus.late || status == ContributionStatus.missed;
  bool get isSubmitted => status == ContributionStatus.submitted;
  bool get isRejected => status == ContributionStatus.rejected;
  bool get needsPayment => status == ContributionStatus.pending || status == ContributionStatus.rejected;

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
      paymentMethod: PaymentMethod.values.firstWhere(
        (e) => e.name == (data['paymentMethod'] ?? 'manual'),
        orElse: () => PaymentMethod.manual,
      ),
      uniqueCode: data['uniqueCode'] ?? 0,
      paymentProofUrl: data['paymentProofUrl'],
      submittedAt: data['submittedAt'] != null
          ? (data['submittedAt'] as Timestamp).toDate()
          : null,
      verifiedBy: data['verifiedBy'],
      rejectReason: data['rejectReason'],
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
      'paymentMethod': paymentMethod.name,
      'uniqueCode': uniqueCode,
      'paymentProofUrl': paymentProofUrl,
      'submittedAt': submittedAt != null ? Timestamp.fromDate(submittedAt!) : null,
      'verifiedBy': verifiedBy,
      'rejectReason': rejectReason,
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
    PaymentMethod? paymentMethod,
    int? uniqueCode,
    String? paymentProofUrl,
    DateTime? submittedAt,
    String? verifiedBy,
    String? rejectReason,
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
      paymentMethod: paymentMethod ?? this.paymentMethod,
      uniqueCode: uniqueCode ?? this.uniqueCode,
      paymentProofUrl: paymentProofUrl ?? this.paymentProofUrl,
      submittedAt: submittedAt ?? this.submittedAt,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      rejectReason: rejectReason ?? this.rejectReason,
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
        paymentMethod,
        uniqueCode,
        paymentProofUrl,
        submittedAt,
        verifiedBy,
        rejectReason,
      ];
}
