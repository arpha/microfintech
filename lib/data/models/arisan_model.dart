import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum ArisanStatus { active, completed, cancelled }

class ArisanModel extends Equatable {
  final String id;
  final String name;
  final String tenantId;
  final double amount; // Amount per period
  final String frequency; // 'weekly', 'monthly'
  final List<String> memberIds;
  final List<ArisanRound> rounds;
  final ArisanStatus status;
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime createdAt;

  const ArisanModel({
    required this.id,
    required this.name,
    required this.tenantId,
    required this.amount,
    required this.frequency,
    required this.memberIds,
    required this.rounds,
    required this.status,
    required this.startDate,
    this.endDate,
    required this.createdAt,
  });

  int get totalMembers => memberIds.length;
  int get currentRound => rounds.where((r) => r.isCompleted).length + 1;
  double get totalPot => amount * totalMembers;

  factory ArisanModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ArisanModel(
      id: doc.id,
      name: data['name'] ?? '',
      tenantId: data['tenantId'] ?? '',
      amount: (data['amount'] ?? 0).toDouble(),
      frequency: data['frequency'] ?? 'monthly',
      memberIds: List<String>.from(data['memberIds'] ?? []),
      rounds: (data['rounds'] as List<dynamic>?)
              ?.map((r) => ArisanRound.fromMap(r))
              .toList() ??
          [],
      status: ArisanStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ArisanStatus.active,
      ),
      startDate: (data['startDate'] as Timestamp).toDate(),
      endDate: data['endDate'] != null
          ? (data['endDate'] as Timestamp).toDate()
          : null,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'tenantId': tenantId,
      'amount': amount,
      'frequency': frequency,
      'memberIds': memberIds,
      'rounds': rounds.map((r) => r.toMap()).toList(),
      'status': status.name,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  @override
  List<Object?> get props => [
        id,
        name,
        tenantId,
        amount,
        frequency,
        memberIds,
        rounds,
        status,
        startDate,
        endDate,
        createdAt,
      ];
}

class ArisanRound extends Equatable {
  final int roundNumber;
  final String winnerId;
  final String winnerName;
  final DateTime drawDate;
  final bool isCompleted;
  final List<ArisanPayment> payments;

  const ArisanRound({
    required this.roundNumber,
    required this.winnerId,
    required this.winnerName,
    required this.drawDate,
    required this.isCompleted,
    required this.payments,
  });

  factory ArisanRound.fromMap(Map<String, dynamic> map) {
    return ArisanRound(
      roundNumber: map['roundNumber'] ?? 0,
      winnerId: map['winnerId'] ?? '',
      winnerName: map['winnerName'] ?? '',
      drawDate: (map['drawDate'] as Timestamp).toDate(),
      isCompleted: map['isCompleted'] ?? false,
      payments: (map['payments'] as List<dynamic>?)
              ?.map((p) => ArisanPayment.fromMap(p))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'roundNumber': roundNumber,
      'winnerId': winnerId,
      'winnerName': winnerName,
      'drawDate': Timestamp.fromDate(drawDate),
      'isCompleted': isCompleted,
      'payments': payments.map((p) => p.toMap()).toList(),
    };
  }

  @override
  List<Object?> get props => [
        roundNumber,
        winnerId,
        winnerName,
        drawDate,
        isCompleted,
        payments,
      ];
}

class ArisanPayment extends Equatable {
  final String memberId;
  final String memberName;
  final bool isPaid;
  final DateTime? paidAt;

  const ArisanPayment({
    required this.memberId,
    required this.memberName,
    required this.isPaid,
    this.paidAt,
  });

  factory ArisanPayment.fromMap(Map<String, dynamic> map) {
    return ArisanPayment(
      memberId: map['memberId'] ?? '',
      memberName: map['memberName'] ?? '',
      isPaid: map['isPaid'] ?? false,
      paidAt: map['paidAt'] != null
          ? (map['paidAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'memberId': memberId,
      'memberName': memberName,
      'isPaid': isPaid,
      'paidAt': paidAt != null ? Timestamp.fromDate(paidAt!) : null,
    };
  }

  @override
  List<Object?> get props => [memberId, memberName, isPaid, paidAt];
}
