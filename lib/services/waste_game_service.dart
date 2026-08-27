import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:microfintech/data/models/waste_card_model.dart';
import 'package:microfintech/services/user_service.dart';

class WasteGameService {
  static final WasteGameService _instance = WasteGameService._internal();
  factory WasteGameService() => _instance;
  WasteGameService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _collectionRef(String tenantId) =>
      _db.collection('tenants').doc(tenantId).collection('user_card_collections');

  // Master Data: Generate 100 cards based on ID
  WasteCardModel getCardById(int id) {
    if (id < 1 || id > 100) id = 1;

    String type = id <= 50 ? 'Plastic' : 'Metal';
    String rarityName;
    CardRarity rarity;

    if (id % 20 == 0) {
      rarity = CardRarity.legendary;
      rarityName = 'Legendary';
    } else if (id % 10 == 0) {
      rarity = CardRarity.epic;
      rarityName = 'Epic';
    } else if (id % 5 == 0) {
      rarity = CardRarity.rare;
      rarityName = 'Rare';
    } else {
      rarity = CardRarity.common;
      rarityName = 'Common';
    }

    String namePrefix = type == 'Plastic' ? 'Plasto' : 'Metalo';
    String characterName = '$namePrefix-#$id';
    String imagePath = 'https://api.dicebear.com/7.x/bottts-neutral/png?seed=card-$id&backgroundColor=b6e3f4,c0aede,d1d4f9';
    
    // Custom AI Characters
    if (id == 1) {
      characterName = 'Plasto Pup';
      imagePath = 'assets/images/quests/plasto_pup.png';
    } else if (id == 5) {
      characterName = 'Alumi Knight';
      imagePath = 'assets/images/quests/alumi_knight.png';
    } else if (id == 10) {
      characterName = 'Glass Guardian';
      imagePath = 'assets/images/quests/glass_guardian.png';
    } else if (id == 15) {
      characterName = 'Carton Crusader';
      imagePath = 'assets/images/quests/carton_crusader.png';
    } else if (id == 30) {
      characterName = 'Polymer Paladin';
      imagePath = 'assets/images/quests/polymer_paladin.png';
    } else if (id == 52) {
      characterName = 'Tin Trooper';
      imagePath = 'assets/images/quests/tin_trooper.png';
    } else if (id == 100) {
      characterName = 'Eco Emperor';
      imagePath = 'assets/images/quests/eco_emperor.png';
    }

    return WasteCardModel(
      id: id,
      name: characterName,
      description: 'A powerful $rarityName $type warrior born from recycled materials.',
      rarity: rarity,
      type: type,
      imageUrl: imagePath,
    );
  }

  // Gacha Logic: Draw a random card
  WasteCardModel drawRandomCard() {
    final random = Random();
    final roll = random.nextInt(100); // 0-99
    
    int rarityTier;
    if (roll < 5) { // 5% Legendary
      rarityTier = 20 * (random.nextInt(5) + 1); 
    } else if (roll < 15) { // 10% Epic
      rarityTier = 10 * (random.nextInt(10) + 1);
    } else if (roll < 40) { // 25% Rare
      rarityTier = 5 * (random.nextInt(20) + 1);
    } else { // 60% Common
      rarityTier = random.nextInt(100) + 1;
    }
    
    // Ensure ID stays within 1-100
    int finalId = rarityTier.clamp(1, 100);
    return getCardById(finalId);
  }

  // Save collected card to user's collection
  Future<void> addCardToCollection(String tenantId, String userId, int cardId) async {
    final docRef = _collectionRef(tenantId).doc(userId);
    final doc = await docRef.get();

    if (!doc.exists) {
      final newCollection = UserCardCollection(
        userId: userId,
        collectedCardIds: [cardId],
        cardCounts: {cardId: 1},
        lastCollectedAt: DateTime.now(),
      );
      await docRef.set(newCollection.toMap());
    } else {
      final collection = UserCardCollection.fromMap(userId, doc.data()!);
      
      final updatedIds = List<int>.from(collection.collectedCardIds);
      if (!updatedIds.contains(cardId)) {
        updatedIds.add(cardId);
      }

      final updatedCounts = Map<int, int>.from(collection.cardCounts);
      updatedCounts[cardId] = (updatedCounts[cardId] ?? 0) + 1;

      await docRef.update({
        'collectedCardIds': updatedIds,
        'cardCounts': updatedCounts.map((key, value) => MapEntry(key.toString(), value)),
        'lastCollectedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // Get user collection stream
  Stream<UserCardCollection?> getUserCollectionStream(String tenantId, String userId) {
    return _collectionRef(tenantId).doc(userId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserCardCollection.fromMap(userId, doc.data()!);
    });
  }
}
