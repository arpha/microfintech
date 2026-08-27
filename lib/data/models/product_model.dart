import 'package:cloud_firestore/cloud_firestore.dart';

enum MarketplaceTransactionType {
  sell,
  service,
  jastip,
  barter,
  free,
}

enum ProductStatus { open, closed }

class ProductModel {
  final String id;
  final String tenantId;
  final String sellerId;
  final String sellerName;
  final String sellerPhone;
  final String? sellerPhotoUrl;
  final String name;
  final String description;
  final double price;
  final List<String> imageUrls;
  final String category;
  final MarketplaceTransactionType transactionType;
  final String? barterRequirements;
  final String? locationInfo;
  final bool isVerified;
  final int viewCount;
  final DateTime createdAt;
  final bool isActive;
  final DateTime? poDeadline;
  final int? minOrder;
  final ProductStatus status;
  final DateTime? lastResetAt;
  final Map<String, int>? monthlyViews;
  final bool isArchived;
  final bool wasPostedAsPremium;
  final DateTime? pushedAt;
  final bool isSellerPremium;
  final String? estimatedDelivery;

  ProductModel({
    required this.id,
    required this.tenantId,
    required this.sellerId,
    required this.sellerName,
    required this.sellerPhone,
    this.sellerPhotoUrl,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrls,
    required this.category,
    required this.transactionType,
    this.barterRequirements,
    this.locationInfo,
    this.isVerified = false,
    this.viewCount = 0,
    required this.createdAt,
    this.isActive = true,
    this.poDeadline,
    this.minOrder,
    required this.status,
    this.lastResetAt,
    this.monthlyViews,
    this.isArchived = false,
    this.wasPostedAsPremium = false,
    this.pushedAt,
    this.isSellerPremium = false,
    this.estimatedDelivery,
  });

  factory ProductModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return ProductModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      sellerId: data['sellerId'] ?? '',
      sellerName: data['sellerName'] ?? '',
      sellerPhone: data['sellerPhone'] ?? '',
      sellerPhotoUrl: data['sellerPhotoUrl'],
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      price: (data['price'] ?? 0).toDouble(),
      imageUrls: List<String>.from(data['imageUrls'] ?? []),
      category: data['category'] ?? 'Umum',
      transactionType: MarketplaceTransactionType.values.firstWhere(
        (e) => e.name == (data['transactionType'] ?? 'sell'),
        orElse: () => MarketplaceTransactionType.sell,
      ),
      barterRequirements: data['barterRequirements'],
      locationInfo: data['locationInfo'],
      isVerified: data['isVerified'] ?? false,
      viewCount: data['viewCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
      poDeadline: data['poDeadline'] != null ? (data['poDeadline'] as Timestamp).toDate() : null,
      minOrder: data['minOrder'],
      status: ProductStatus.values.firstWhere((e) => e.name == (data['status'] ?? 'open')),
      lastResetAt: data['lastResetAt'] != null ? (data['lastResetAt'] as Timestamp).toDate() : null,
      monthlyViews: data['monthlyViews'] != null ? Map<String, int>.from(data['monthlyViews']) : null,
      isArchived: data['isArchived'] ?? false,
      wasPostedAsPremium: data['wasPostedAsPremium'] ?? false,
      pushedAt: data['pushedAt'] != null ? (data['pushedAt'] as Timestamp).toDate() : null,
      isSellerPremium: false, // UI only field
      estimatedDelivery: data['estimatedDelivery'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'sellerId': sellerId,
      'sellerName': sellerName,
      'sellerPhone': sellerPhone,
      'sellerPhotoUrl': sellerPhotoUrl,
      'name': name,
      'description': description,
      'price': price,
      'imageUrls': imageUrls,
      'category': category,
      'transactionType': transactionType.name,
      'barterRequirements': barterRequirements,
      'locationInfo': locationInfo,
      'isVerified': isVerified,
      'viewCount': viewCount,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
      'poDeadline': poDeadline != null ? Timestamp.fromDate(poDeadline!) : null,
      'minOrder': minOrder,
      'status': status.name,
      'lastResetAt': lastResetAt != null ? Timestamp.fromDate(lastResetAt!) : null,
      'monthlyViews': monthlyViews,
      'isArchived': isArchived,
      'wasPostedAsPremium': wasPostedAsPremium,
      'pushedAt': pushedAt != null ? Timestamp.fromDate(pushedAt!) : null,
      'estimatedDelivery': estimatedDelivery,
    };
  }

  bool get isPOOpen {
    if (status == ProductStatus.closed) return false;
    if (poDeadline == null) return true;
    return DateTime.now().isBefore(poDeadline!);
  }

  ProductModel copyWith({
    String? id,
    String? tenantId,
    String? sellerId,
    String? sellerName,
    String? sellerPhone,
    String? sellerPhotoUrl,
    String? name,
    String? description,
    double? price,
    List<String>? imageUrls,
    String? category,
    MarketplaceTransactionType? transactionType,
    String? barterRequirements,
    String? locationInfo,
    bool? isVerified,
    int? viewCount,
    DateTime? createdAt,
    bool? isActive,
    DateTime? poDeadline,
    int? minOrder,
    ProductStatus? status,
    DateTime? lastResetAt,
    Map<String, int>? monthlyViews,
    bool? isArchived,
    bool? wasPostedAsPremium,
    DateTime? pushedAt,
    bool? isSellerPremium,
    String? estimatedDelivery,
  }) {
    return ProductModel(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      sellerId: sellerId ?? this.sellerId,
      sellerName: sellerName ?? this.sellerName,
      sellerPhone: sellerPhone ?? this.sellerPhone,
      sellerPhotoUrl: sellerPhotoUrl ?? this.sellerPhotoUrl,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      imageUrls: imageUrls ?? this.imageUrls,
      category: category ?? this.category,
      transactionType: transactionType ?? this.transactionType,
      barterRequirements: barterRequirements ?? this.barterRequirements,
      locationInfo: locationInfo ?? this.locationInfo,
      isVerified: isVerified ?? this.isVerified,
      viewCount: viewCount ?? this.viewCount,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
      poDeadline: poDeadline ?? this.poDeadline,
      minOrder: minOrder ?? this.minOrder,
      status: status ?? this.status,
      lastResetAt: lastResetAt ?? this.lastResetAt,
      monthlyViews: monthlyViews ?? this.monthlyViews,
      isArchived: isArchived ?? this.isArchived,
      wasPostedAsPremium: wasPostedAsPremium ?? this.wasPostedAsPremium,
      pushedAt: pushedAt ?? this.pushedAt,
      isSellerPremium: isSellerPremium ?? this.isSellerPremium,
      estimatedDelivery: estimatedDelivery ?? this.estimatedDelivery,
    );
  }
}
