import 'dart:async';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

class IAPService {
  static final IAPService instance = IAPService._internal();
  IAPService._internal();

  final InAppPurchase _iap = InAppPurchase.instance;
  late StreamSubscription<List<PurchaseDetails>> _subscription;
  
  // Public streams for UI binding
  final _purchaseController = StreamController<PurchaseDetails>.broadcast();
  Stream<PurchaseDetails> get purchaseUpdates => _purchaseController.stream;

  bool _isAvailable = false;
  bool get isAvailable => _isAvailable;

  Future<void> initialize() async {
    _isAvailable = await _iap.isAvailable();
    
    final purchaseUpdated = _iap.purchaseStream;
    _subscription = purchaseUpdated.listen(
      (purchaseDetailsList) {
        _handlePurchaseUpdates(purchaseDetailsList);
      },
      onDone: () {
        _subscription.cancel();
      },
      onError: (error) {
        debugPrint('IAP Error: $error');
      },
    );
  }

  void _handlePurchaseUpdates(List<PurchaseDetails> purchaseDetailsList) {
    for (var purchase in purchaseDetailsList) {
      if (purchase.status == PurchaseStatus.pending) {
        // Handle pending
      } else {
        if (purchase.status == PurchaseStatus.error) {
          debugPrint('Purchase Error: ${purchase.error}');
        } else if (purchase.status == PurchaseStatus.purchased ||
                   purchase.status == PurchaseStatus.restored) {
          // Verify purchase
        }
        
        if (purchase.pendingCompletePurchase) {
          _iap.completePurchase(purchase);
        }
        
        _purchaseController.add(purchase);
      }
    }
  }

  Future<List<ProductDetails>> getProducts(Set<String> ids) async {
    final response = await _iap.queryProductDetails(ids);
    if (response.error != null) {
      throw Exception(response.error?.message);
    }
    return response.productDetails;
  }

  Future<void> buyNonConsumable(ProductDetails product) async {
    final purchaseParam = PurchaseParam(productDetails: product);
    await _iap.buyNonConsumable(purchaseParam: purchaseParam);
  }

  Future<void> manageSubscription() async {
    final Uri url = Uri.parse('https://play.google.com/store/account/subscriptions');
    
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      debugPrint('Could not launch $url');
    }
  }

  void dispose() {
    _subscription.cancel();
    _purchaseController.close();
  }
}

// Mock classes for simulation (Keep for type safety if needed elsewhere, but not used in flow)
class MockProductDetails implements ProductDetails {
  @override
  final String id;
  @override
  final String title;
  @override
  final String description;
  @override
  final String price;
  @override
  final double rawPrice;
  @override
  final String currencyCode;
  @override
  final String currencySymbol = 'Rp';

  MockProductDetails({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.rawPrice,
    required this.currencyCode,
  });
}

class MockPurchaseDetails extends PurchaseDetails {
  final bool autoRenewing;

  MockPurchaseDetails({
    required String productID,
    required PurchaseStatus status,
    required String? transactionDate,
    this.autoRenewing = true,
  }) : super(
          productID: productID,
          status: status,
          transactionDate: transactionDate,
          verificationData: PurchaseVerificationData(
            localVerificationData: 'mock_local',
            serverVerificationData: 'mock_server',
            source: 'mock',
          ),
        );
}
