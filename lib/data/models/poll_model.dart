import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class PollModel extends Equatable {
  final String id;
  final String tenantId;
  final String title;
  final String? description;
  final List<String> options;
  final String createdBy;
  final String creatorName;
  final DateTime createdAt;
  final DateTime deadline;
  final bool isActive;

  const PollModel({
    required this.id,
    required this.tenantId,
    required this.title,
    this.description,
    required this.options,
    required this.createdBy,
    required this.creatorName,
    required this.createdAt,
    required this.deadline,
    this.isActive = true,
  });

  factory PollModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PollModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      title: data['title'] ?? '',
      description: data['description'],
      options: List<String>.from(data['options'] ?? []),
      createdBy: data['createdBy'] ?? '',
      creatorName: data['creatorName'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      deadline: (data['deadline'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'title': title,
      'description': description,
      'options': options,
      'createdBy': createdBy,
      'creatorName': creatorName,
      'createdAt': Timestamp.fromDate(createdAt),
      'deadline': Timestamp.fromDate(deadline),
      'isActive': isActive,
    };
  }

  bool get isExpired => DateTime.now().isAfter(deadline);
  bool get canVote => isActive && !isExpired;

  @override
  List<Object?> get props => [
        id, tenantId, title, description, options,
        createdBy, creatorName, createdAt, deadline, isActive,
      ];
}

class PollVote extends Equatable {
  final String id;
  final String pollId;
  final String memberId;
  final String memberName;
  final int selectedOption;
  final DateTime votedAt;

  const PollVote({
    required this.id,
    required this.pollId,
    required this.memberId,
    required this.memberName,
    required this.selectedOption,
    required this.votedAt,
  });

  factory PollVote.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return PollVote(
      id: doc.id,
      pollId: data['pollId'] ?? '',
      memberId: data['memberId'] ?? '',
      memberName: data['memberName'] ?? '',
      selectedOption: data['selectedOption'] ?? 0,
      votedAt: (data['votedAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'pollId': pollId,
      'memberId': memberId,
      'memberName': memberName,
      'selectedOption': selectedOption,
      'votedAt': Timestamp.fromDate(votedAt),
    };
  }

  @override
  List<Object?> get props => [id, pollId, memberId, memberName, selectedOption, votedAt];
}
