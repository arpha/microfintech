import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum TransactionType {
  contributionPayment,
  arisanPayment,
  arisanWin,
  withdrawal,
  deposit,
  penalty,
  expense, // Pengeluaran kas
}

enum PaymentMethod {
  manual,
  midtrans,
}

class TransactionModel extends Equatable {
  final String id;
  final String tenantId;
  final String? memberId;
  final String? memberName;
  final TransactionType type;
  final PaymentMethod paymentMethod;
  final double amount;
  final String description;
  final String? referenceId; // ID of related contribution/arisan
  final String? proofUrl; // Image proof URL
  final DateTime createdAt;
  final String createdBy;

  const TransactionModel({
    required this.id,
    required this.tenantId,
    this.memberId,
    this.memberName,
    required this.type,
    this.paymentMethod = PaymentMethod.manual,
    required this.amount,
    required this.description,
    this.referenceId,
    this.proofUrl,
    required this.createdAt,
    required this.createdBy,
  });

  bool get isCredit =>
      type == TransactionType.contributionPayment ||
      type == TransactionType.arisanPayment ||
      type == TransactionType.deposit ||
      type == TransactionType.penalty;

  bool get isDebit =>
      type == TransactionType.arisanWin || 
      type == TransactionType.withdrawal ||
      type == TransactionType.expense;

  factory TransactionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TransactionModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      memberId: data['memberId'],
      memberName: data['memberName'],
      type: TransactionType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => TransactionType.deposit,
      ),
      paymentMethod: PaymentMethod.values.firstWhere(
        (e) => e.name == (data['paymentMethod'] ?? 'manual'),
        orElse: () => PaymentMethod.manual,
      ),
      amount: (data['amount'] ?? 0).toDouble(),
      description: data['description'] ?? '',
      referenceId: data['referenceId'],
      proofUrl: data['proofUrl'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      createdBy: data['createdBy'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'memberId': memberId,
      'memberName': memberName,
      'type': type.name,
      'paymentMethod': paymentMethod.name,
      'amount': amount,
      'description': description,
      'referenceId': referenceId,
      'proofUrl': proofUrl,
      'createdAt': Timestamp.fromDate(createdAt),
      'createdBy': createdBy,
    };
  }

  String get typeLabel {
    switch (type) {
      case TransactionType.contributionPayment:
        return 'Iuran Kas';
      case TransactionType.arisanPayment:
        return 'Bayar Arisan';
      case TransactionType.arisanWin:
        return 'Menang Arisan';
      case TransactionType.withdrawal:
        return 'Penarikan';
      case TransactionType.deposit:
        return 'Setoran/Sumbangan';
      case TransactionType.penalty:
        return 'Denda';
      case TransactionType.expense:
        return 'Pengeluaran';
    }
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        memberId,
        memberName,
        type,
        paymentMethod,
        amount,
        description,
        referenceId,
        proofUrl,
        createdAt,
        createdBy,
      ];
}
