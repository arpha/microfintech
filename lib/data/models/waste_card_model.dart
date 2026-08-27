enum CardRarity { common, rare, epic, legendary }

class WasteCardModel {
  final int id;
  final String name;
  final String description;
  final CardRarity rarity;
  final String type; // e.g., 'Plastic', 'Metal'
  final String imageUrl;

  WasteCardModel({
    required this.id,
    required this.name,
    required this.description,
    required this.rarity,
    required this.type,
    required this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'rarity': rarity.name,
      'type': type,
      'imageUrl': imageUrl,
    };
  }

  factory WasteCardModel.fromMap(Map<String, dynamic> map) {
    return WasteCardModel(
      id: map['id'] ?? 0,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      rarity: CardRarity.values.firstWhere((e) => e.name == map['rarity'], orElse: () => CardRarity.common),
      type: map['type'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
    );
  }
}

class UserCardCollection {
  final String userId;
  final List<int> collectedCardIds;
  final Map<int, int> cardCounts; // To track duplicates: {cardId: count}
  final DateTime lastCollectedAt;

  UserCardCollection({
    required this.userId,
    required this.collectedCardIds,
    required this.cardCounts,
    required this.lastCollectedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'collectedCardIds': collectedCardIds,
      'cardCounts': cardCounts.map((key, value) => MapEntry(key.toString(), value)),
      'lastCollectedAt': lastCollectedAt,
    };
  }

  factory UserCardCollection.fromMap(String userId, Map<String, dynamic> map) {
    final counts = <int, int>{};
    if (map['cardCounts'] != null) {
      (map['cardCounts'] as Map).forEach((key, value) {
        counts[int.parse(key.toString())] = value;
      });
    }
    return UserCardCollection(
      userId: userId,
      collectedCardIds: List<int>.from(map['collectedCardIds'] ?? []),
      cardCounts: counts,
      lastCollectedAt: (map['lastCollectedAt'] as dynamic)?.toDate() ?? DateTime.now(),
    );
  }
}
