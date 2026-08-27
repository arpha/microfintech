import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class FeedModel extends Equatable {
  final String id;
  final String tenantId;
  final String content;
  final List<String> imageUrls;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;
  final String authorRole; // 'ketua', 'bendahara', 'admin', etc. for badge display
  final List<String> taggedMemberIds; // IDs of members tagged in the post
  final List<String> taggedMemberNames; // Names of members tagged in the post
  final List<String> likedByMemberIds; // IDs of members who liked the post
  final int likeCount;
  final int commentCount;
  final String status; // 'approved', 'pending'
  final DateTime createdAt;
  final DateTime? updatedAt;

  const FeedModel({
    this.id = '',
    required this.tenantId,
    required this.content,
    this.imageUrls = const [],
    required this.authorId,
    required this.authorName,
    this.authorPhotoUrl,
    this.authorRole = 'anggota',
    this.taggedMemberIds = const [],
    this.taggedMemberNames = const [],
    this.likedByMemberIds = const [],
    this.likeCount = 0,
    this.commentCount = 0,
    this.status = 'approved',
    required this.createdAt,
    this.updatedAt,
  });

  factory FeedModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return FeedModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      content: data['content'] ?? '',
      imageUrls: List<String>.from(data['imageUrls'] ?? []),
      authorId: data['authorId'] ?? '',
      authorName: data['authorName'] ?? '',
      authorPhotoUrl: data['authorPhotoUrl'],
      authorRole: data['authorRole'] ?? 'anggota',
      taggedMemberIds: List<String>.from(data['taggedMemberIds'] ?? []),
      taggedMemberNames: List<String>.from(data['taggedMemberNames'] ?? []),
      likedByMemberIds: List<String>.from(data['likedByMemberIds'] ?? []),
      likeCount: data['likeCount'] ?? 0,
      commentCount: data['commentCount'] ?? 0,
      status: data['status'] ?? 'approved',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      updatedAt: data['updatedAt'] != null 
          ? (data['updatedAt'] as Timestamp).toDate() 
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'content': content,
      'imageUrls': imageUrls,
      'authorId': authorId,
      'authorName': authorName,
      'authorPhotoUrl': authorPhotoUrl,
      'authorRole': authorRole,
      'taggedMemberIds': taggedMemberIds,
      'taggedMemberNames': taggedMemberNames,
      'likedByMemberIds': likedByMemberIds,
      'likeCount': likeCount,
      'commentCount': commentCount,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
    };
  }

  FeedModel copyWith({
    String? id,
    String? tenantId,
    String? content,
    List<String>? imageUrls,
    String? authorId,
    String? authorName,
    String? authorPhotoUrl,
    String? authorRole,
    List<String>? taggedMemberIds,
    List<String>? taggedMemberNames,
    List<String>? likedByMemberIds,
    int? likeCount,
    int? commentCount,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return FeedModel(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      content: content ?? this.content,
      imageUrls: imageUrls ?? this.imageUrls,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorPhotoUrl: authorPhotoUrl ?? this.authorPhotoUrl,
      authorRole: authorRole ?? this.authorRole,
      taggedMemberIds: taggedMemberIds ?? this.taggedMemberIds,
      taggedMemberNames: taggedMemberNames ?? this.taggedMemberNames,
      likedByMemberIds: likedByMemberIds ?? this.likedByMemberIds,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        content,
        imageUrls,
        authorId,
        authorName,
        authorPhotoUrl,
        authorRole,
        taggedMemberIds,
        taggedMemberNames,
        likedByMemberIds,
        likeCount,
        commentCount,
        status,
        createdAt,
        updatedAt,
      ];
}
