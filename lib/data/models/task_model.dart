import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum TaskStatus { todo, inProgress, inReview, done }

enum TaskPriority { low, medium, high }

class TaskModel extends Equatable {
  final String id;
  final String tenantId;
  final String title;
  final String description;
  final TaskStatus status;
  final TaskPriority priority;
  final String creatorId;
  final String creatorName;
  final String assigneeId;
  final String assigneeName;
  final DateTime? deadline;
  final DateTime createdAt;

  const TaskModel({
    required this.id,
    required this.tenantId,
    required this.title,
    required this.description,
    this.status = TaskStatus.todo,
    this.priority = TaskPriority.medium,
    required this.creatorId,
    required this.creatorName,
    required this.assigneeId,
    required this.assigneeName,
    this.deadline,
    required this.createdAt,
  });

  factory TaskModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TaskModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      status: TaskStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => TaskStatus.todo,
      ),
      priority: TaskPriority.values.firstWhere(
        (e) => e.name == data['priority'],
        orElse: () => TaskPriority.medium,
      ),
      creatorId: data['creatorId'] ?? '',
      creatorName: data['creatorName'] ?? '',
      assigneeId: data['assigneeId'] ?? '',
      assigneeName: data['assigneeName'] ?? '',
      deadline: data['deadline'] != null 
          ? (data['deadline'] as Timestamp).toDate() 
          : null,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'title': title,
      'description': description,
      'status': status.name,
      'priority': priority.name,
      'creatorId': creatorId,
      'creatorName': creatorName,
      'assigneeId': assigneeId,
      'assigneeName': assigneeName,
      'deadline': deadline != null ? Timestamp.fromDate(deadline!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  TaskModel copyWith({
    String? title,
    String? description,
    TaskStatus? status,
    TaskPriority? priority,
    String? assigneeId,
    String? assigneeName,
    DateTime? deadline,
  }) {
    return TaskModel(
      id: id,
      tenantId: tenantId,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      creatorId: creatorId,
      creatorName: creatorName,
      assigneeId: assigneeId ?? this.assigneeId,
      assigneeName: assigneeName ?? this.assigneeName,
      deadline: deadline ?? this.deadline,
      createdAt: createdAt,
    );
  }

  String get statusLabel {
    switch (status) {
      case TaskStatus.todo:
      case TaskStatus.inProgress:
      case TaskStatus.inReview:
        return 'Belum Selesai';
      case TaskStatus.done:
        return 'Selesai';
    }
  }

  String get priorityLabel {
    switch (priority) {
      case TaskPriority.low:
        return 'Rendah';
      case TaskPriority.medium:
        return 'Sedang';
      case TaskPriority.high:
        return 'Tinggi';
    }
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        title,
        description,
        status,
        priority,
        creatorId,
        creatorName,
        assigneeId,
        assigneeName,
        deadline,
        createdAt,
      ];
}
