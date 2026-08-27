import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class CommentModel extends Equatable {
  final String id;
  final String feedId;
  final String authorId;
  final String authorName;
  final String? authorPhotoUrl;
  final String authorRole; // 'ketua', 'bendahara', 'member', etc.
  final String content; // Text content (empty if sticker only)
  final String? stickerUrl; // URL/Path to sticker image if applicable
  final DateTime createdAt;

  const CommentModel({
    this.id = '',
    required this.feedId,
    required this.authorId,
    required this.authorName,
    this.authorPhotoUrl,
    this.authorRole = 'anggota',
    this.content = '',
    this.stickerUrl,
    required this.createdAt,
  });

  factory CommentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CommentModel(
      id: doc.id,
      feedId: data['feedId'] ?? '',
      authorId: data['authorId'] ?? '',
      authorName: data['authorName'] ?? '',
      authorPhotoUrl: data['authorPhotoUrl'],
      authorRole: data['authorRole'] ?? 'anggota',
      content: data['content'] ?? '',
      stickerUrl: data['stickerUrl'],
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'feedId': feedId,
      'authorId': authorId,
      'authorName': authorName,
      'authorPhotoUrl': authorPhotoUrl,
      'authorRole': authorRole,
      'content': content,
      'stickerUrl': stickerUrl,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  CommentModel copyWith({
    String? id,
    String? feedId,
    String? authorId,
    String? authorName,
    String? authorPhotoUrl,
    String? authorRole,
    String? content,
    String? stickerUrl,
    DateTime? createdAt,
  }) {
    return CommentModel(
      id: id ?? this.id,
      feedId: feedId ?? this.feedId,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorPhotoUrl: authorPhotoUrl ?? this.authorPhotoUrl,
      authorRole: authorRole ?? this.authorRole,
      content: content ?? this.content,
      stickerUrl: stickerUrl ?? this.stickerUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  bool get isSticker => stickerUrl != null && stickerUrl!.isNotEmpty;

  @override
  List<Object?> get props => [
        id,
        feedId,
        authorId,
        authorName,
        authorPhotoUrl,
        authorRole,
        content,
        stickerUrl,
        createdAt,
      ];
}
