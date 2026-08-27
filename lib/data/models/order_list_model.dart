import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class OrderListModel {
  final String id;
  final String productId;
  final String buyerId;
  final String buyerName;
  final String buyerPhone;
  final int quantity;
  final String? notes;
  final DateTime createdAt;

  OrderListModel({
    required this.id,
    required this.productId,
    required this.buyerId,
    required this.buyerName,
    required this.buyerPhone,
    required this.quantity,
    this.notes,
    required this.createdAt,
  });

  factory OrderListModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>? ?? {};
    
    // Safer Date Parsing
    DateTime createdAtDate = DateTime.now();
    try {
      if (data['createdAt'] is Timestamp) {
        createdAtDate = (data['createdAt'] as Timestamp).toDate();
      }
    } catch (e) {
      debugPrint('Error parsing order timestamp for ${doc.id}: $e');
    }

    return OrderListModel(
      id: doc.id,
      productId: data['productId'] as String? ?? '',
      buyerId: data['buyerId'] as String? ?? '',
      buyerName: data['buyerName'] as String? ?? 'Pembeli',
      buyerPhone: data['buyerPhone'] as String? ?? '',
      quantity: (data['quantity'] as num?)?.toInt() ?? 1,
      notes: data['notes'] as String?,
      createdAt: createdAtDate,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'buyerId': buyerId,
      'buyerName': buyerName,
      'buyerPhone': buyerPhone,
      'quantity': quantity,
      'notes': notes,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
