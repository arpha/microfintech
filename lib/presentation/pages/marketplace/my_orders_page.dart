import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/order_list_model.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';

class MyOrdersPage extends StatefulWidget {
  const MyOrdersPage({super.key});

  @override
  State<MyOrdersPage> createState() => _MyOrdersPageState();
}

class _MyOrdersPageState extends State<MyOrdersPage> {
  final _firestoreService = FirestoreService();
  Stream<List<OrderListModel>>? _ordersStream;
  String? _lastTenantId;
  String? _lastUserId;

  String? get _tenantId => TenantService.instance.currentTenantId;
  String? get _userId => UserService.instance.currentUser?.id;

  void _initStream() {
    final tenantId = _tenantId;
    final userId = _userId;

    if (tenantId != null && userId != null) {
      if (tenantId != _lastTenantId || userId != _lastUserId) {
        _lastTenantId = tenantId;
        _lastUserId = userId;
        _ordersStream = _firestoreService.getUserOrdersStream(tenantId, userId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    _initStream();
    
    if (_ordersStream == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Pesanan Saya'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // Background
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            ),
          ),
          
          // Decorative Blurs
          Positioned(
            top: -100.h,
            left: -100.w,
            child: _buildBlurCircle(300.w, AppTheme.primaryColor.withOpacity(0.4)),
          ),

          SafeArea(
            child: StreamBuilder<List<OrderListModel>>(
              stream: _ordersStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
                }

                final orders = snapshot.data ?? [];
                if (orders.isEmpty) {
                  return _buildEmptyState(isDark);
                }

                return ListView.builder(
                  padding: EdgeInsets.all(20.w),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    return _buildOrderCard(order, isDark);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(OrderListModel order, bool isDark) {
    if (_tenantId == null) return const SizedBox.shrink();

    return FutureBuilder<ProductModel?>(
      future: _firestoreService.getProduct(_tenantId!, order.productId),
      builder: (context, snapshot) {
        final product = snapshot.data;
        
        return Container(
          margin: EdgeInsets.only(bottom: 16.h),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
            borderRadius: BorderRadius.circular(24.r),
            border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: InkWell(
            onTap: product != null ? () => context.push('/marketplace/detail/${product.id}') : null,
            borderRadius: BorderRadius.circular(24.r),
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  if (product != null && product.imageUrls.isNotEmpty)
                    CustomNetworkImage(imageUrl: product.imageUrls.first, width: 80.w, height: 80.w, borderRadius: 16.r)
                  else
                    Container(
                      width: 80.w,
                      height: 80.w,
                      decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(16.r)),
                      child: Icon(Icons.image_not_supported_rounded, color: Colors.grey[400]),
                    ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product?.name ?? 'Produk dihapus',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          '${order.quantity} pcs • ${_formatCurrency(product?.price ?? 0)}',
                          style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                        ),
                        SizedBox(height: 8.h),
                        if (product != null && product.estimatedDelivery != null)
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                            decoration: BoxDecoration(color: AppTheme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8.r)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.local_shipping_outlined, size: 12.sp, color: AppTheme.primaryColor),
                                SizedBox(width: 4.w),
                                Text(
                                  'Estimasi: ${product.estimatedDelivery}',
                                  style: TextStyle(fontSize: 10.sp, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        DateFormat('dd MMM').format(order.createdAt),
                        style: TextStyle(fontSize: 10.sp, color: Colors.grey),
                      ),
                      if (product?.poDeadline != null) ...[
                        SizedBox(height: 4.h),
                        _buildStatusBadge(product!),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatusBadge(ProductModel product) {
    final isOpen = product.isPOOpen;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: (isOpen ? Colors.green : Colors.grey).withOpacity(0.1),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Text(
        isOpen ? 'PO Aktif' : 'PO Selesai',
        style: TextStyle(color: isOpen ? Colors.green : Colors.grey, fontSize: 9.sp, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shopping_bag_outlined, size: 80.sp, color: Colors.grey.withOpacity(0.3)),
          SizedBox(height: 16.h),
          Text('Belum ada pesanan', style: TextStyle(fontSize: 16.sp, color: Colors.grey, fontWeight: FontWeight.bold)),
          SizedBox(height: 8.h),
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Mulai Belanja'),
          ),
        ],
      ),
    );
  }

  Widget _buildBlurCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
          child: Container(color: Colors.transparent),
        ),
      ),
    );
  }

  String _formatCurrency(double amount) {
    return NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(amount);
  }
}
