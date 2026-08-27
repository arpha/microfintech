import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/data/models/order_list_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'package:microfintech/services/iap_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class MyProductsPage extends StatefulWidget {
  const MyProductsPage({super.key});

  @override
  State<MyProductsPage> createState() => _MyProductsPageState();
}

class _MyProductsPageState extends State<MyProductsPage> with SingleTickerProviderStateMixin {
  final _firestoreService = FirestoreService();
  late TabController _tabController;
  String _selectedPeriod = 'Semua Waktu';
  bool _isLoadingQuota = false;
  bool _isProcessingEnforcement = false;
  StreamSubscription<PurchaseDetails>? _iapSubscription;

  String? get _tenantId => TenantService.instance.currentTenantId;
  String? get _userId => UserService.instance.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    UserService.instance.addListener(_onUserChanged);

    // Subscribe to IAP updates
    _iapSubscription = IAPService.instance.purchaseUpdates.listen((purchase) {
      _handlePurchaseUpdate(purchase);
    });
  }

  void _handlePurchaseUpdate(PurchaseDetails purchase) {
    if (purchase.status == PurchaseStatus.purchased || purchase.status == PurchaseStatus.restored) {
      int days = 30;
      String package = 'Premium Pasar Bulanan';
      
      if (purchase.productID == 'pasarpro_monthly') {
        days = 30;
        package = 'Premium Pasar Bulanan';
      } else if (purchase.productID == 'pasarpro_yearly') {
        days = 365;
        package = 'Premium Pasar Tahunan';
      }
      
      _updatePremiumStatus(days, package);
    } else if (purchase.status == PurchaseStatus.error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pembelian gagal: ${purchase.error?.message ?? "Unknown error"}'))
        );
      }
    }
  }

  void _onUserChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    UserService.instance.removeListener(_onUserChanged);
    _tabController.dispose();
    _iapSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null || _userId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Iklan Saya'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            margin: EdgeInsets.symmetric(horizontal: 20.w),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
              borderRadius: BorderRadius.circular(15.r),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(12.r),
                color: AppTheme.primaryColor,
              ),
              labelColor: Colors.white,
              unselectedLabelColor: isDark ? Colors.white70 : Colors.black54,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(text: 'Dashboard'),
                Tab(text: 'Produk Saya'),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          // 1. Base Background
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            ),
          ),

          // 2. Mesh Blurs
          Positioned(
            top: -100.h,
            left: -100.w,
            child: _buildBlurCircle(300.w, AppTheme.primaryColor.withOpacity(0.4)),
          ),
          Positioned(
            bottom: -50.h,
            right: -50.w,
            child: _buildBlurCircle(250.w, AppTheme.secondaryColor.withOpacity(0.2)),
          ),

          // Content
          SafeArea(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildDashboardTab(isDark),
                _buildProductsTab(isDark),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 40.0, right: 16.0),
        child: FloatingActionButton(
          onPressed: _isLoadingQuota ? null : _handleNewPost,
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardTab(bool isDark) {
    final now = DateTime.now();
    final firstDayThisMonth = DateTime(now.year, now.month, 1);
    final firstDayLastMonth = DateTime(now.year, now.month - 1, 1);
    final lastDayLastMonth = DateTime(now.year, now.month, 0, 23, 59, 59);
    
    final currentMonthKey = DateFormat('yyyy-MM').format(now);
    final lastMonthKey = DateFormat('yyyy-MM').format(firstDayLastMonth);

    return StreamBuilder<List<ProductModel>>(
      stream: _firestoreService.getProductsStream(_tenantId!, sellerId: _userId),
      builder: (context, productsSnapshot) {
        if (!productsSnapshot.hasData) return const Center(child: CircularProgressIndicator());
        
        final products = productsSnapshot.data!;
        
        return FutureBuilder<List<List<OrderListModel>>>(
          future: Future.wait(products.map((p) => _firestoreService.getProductOrdersStream(_tenantId!, p.id).first)),
          builder: (context, ordersSnapshot) {
            final allOrders = ordersSnapshot.data?.expand((e) => e).toList() ?? [];
            
            // Calculate Stats based on period
            int views = 0;
            int ordersCount = 0;
            double revenue = 0;

            // Session (Current Active PO) Always calculated as comparison
            int sessionOrders = 0;
            double sessionRevenue = 0;

            for (var product in products) {
              final productOrders = allOrders.where((o) => o.productId == product.id);
              final sessionStart = product.lastResetAt ?? product.createdAt;

              // 1. Calculate Session Stats (Always current active PO)
              for (var order in productOrders) {
                if (order.createdAt.isAfter(sessionStart)) {
                  sessionOrders += order.quantity;
                  sessionRevenue += (order.quantity * product.price);
                }
              }

              // 2. Calculate Dashboard Stats based on Filter
              if (_selectedPeriod == 'Semua Waktu') {
                views += product.viewCount;
                for (var order in productOrders) {
                  ordersCount += order.quantity;
                  revenue += (order.quantity * product.price);
                }
              } else if (_selectedPeriod == 'Bulan Ini') {
                views += (product.monthlyViews?[currentMonthKey] ?? 0);
                for (var order in productOrders) {
                  if (order.createdAt.isAfter(firstDayThisMonth)) {
                    ordersCount += order.quantity;
                    revenue += (order.quantity * product.price);
                  }
                }
              } else if (_selectedPeriod == 'Bulan Lalu') {
                views += (product.monthlyViews?[lastMonthKey] ?? 0);
                for (var order in productOrders) {
                  if (order.createdAt.isAfter(firstDayLastMonth) && order.createdAt.isBefore(firstDayThisMonth)) {
                    ordersCount += order.quantity;
                    revenue += (order.quantity * product.price);
                  }
                }
              }
            }

            final isPremium = UserService.instance.isPremiumActive;

            return ListView(
              padding: EdgeInsets.all(20.w),
              children: [
                _buildPremiumSection(isDark),
                SizedBox(height: 24.h),
                
                if (!isPremium) 
                  _buildLockedAnalytics(isDark)
                else ...[
                  _buildSectionHeader('Dashboard Analytics', isDark),
                  SizedBox(height: 16.h),

                // Period Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: ['Semua Waktu', 'Bulan Ini', 'Bulan Lalu'].map((period) {
                      final isSelected = _selectedPeriod == period;
                      return Padding(
                        padding: EdgeInsets.only(right: 8.w),
                        child: FilterChip(
                          selected: isSelected,
                          label: Text(period, style: TextStyle(fontSize: 12.sp, color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87))),
                          onSelected: (val) => setState(() => _selectedPeriod = period),
                          selectedColor: AppTheme.primaryColor,
                          checkmarkColor: Colors.white,
                          backgroundColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r), side: BorderSide.none),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                SizedBox(height: 20.h),
                
                // Stat Cards Grid
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12.w,
                  crossAxisSpacing: 12.w,
                  childAspectRatio: 1.3,
                  children: [
                    _buildStatCard('Dilihat (${_selectedPeriod})', views.toString(), Icons.visibility_outlined, Colors.blue, isDark),
                    _buildStatCard(
                      'Pesanan PO', 
                      '$ordersCount', 
                      Icons.shopping_basket_outlined, 
                      Colors.orange, 
                      isDark,
                      subtitle: 'Sesi Aktif: $sessionOrders',
                    ),
                    _buildStatCard(
                      'Potensi Omzet', 
                      _formatCurrency(revenue), 
                      Icons.payments_outlined, 
                      Colors.green, 
                      isDark,
                      subtitle: 'Sesi Aktif: ${_formatCurrency(sessionRevenue)}',
                    ),
                    _buildStatCard('Iklan Aktif', products.where((p) => p.isActive).length.toString(), Icons.campaign_outlined, Colors.purple, isDark),
                  ],
                ),
                
                if (products.isNotEmpty) ...[
                  SizedBox(height: 32.h),
                  _buildSectionHeader('Progres Per Produk PO', isDark),
                  SizedBox(height: 16.h),
                  ...products.where((p) => p.poDeadline != null).map((p) => _buildProductOrderProgressCard(p, allOrders, isDark)),
                ],
                
                SizedBox(height: 32.h),
                _buildSectionHeader('Analisis Pesanan Termasuk Histori', isDark),
                SizedBox(height: 16.h),

                if (allOrders.isEmpty)
                  _buildEmptyState('Belum ada pesanan masuk', isDark)
                else
                  ...allOrders.reversed.take(10).map((order) {
                    final product = products.cast<ProductModel?>().firstWhere(
                      (p) => p?.id == order.productId,
                      orElse: () => null,
                    );
                    if (product == null) return const SizedBox.shrink();
                    return _buildOrderListItem(order, product, isDark);
                  }),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildProductsTab(bool isDark) {
    final user = UserService.instance.currentUser;
    return StreamBuilder<List<ProductModel>>(
      stream: _firestoreService.getProductsStream(_tenantId!, sellerId: _userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final products = snapshot.data ?? [];
        final activeProducts = products.where((p) => !p.isArchived).toList();
        
        // Use global status from products (populated by FirestoreService)
        final bool isGlobalPremium = products.isNotEmpty && products.first.isSellerPremium;

        // Enforcement: If premium expired and has more than 3 active ads, archive all
        if (user != null && !isGlobalPremium && activeProducts.length > 3) {
          _checkAndEnforceAdQuota(isGlobalPremium, activeProducts.length);
        }

        if (products.isEmpty) {
          return _buildEmptyState('Anda belum memposting apapun', isDark, showButton: true);
        }

        final showWarning = user != null && !isGlobalPremium && activeProducts.length > 3;

        return ListView.builder(
          padding: EdgeInsets.all(20.w),
          itemCount: products.length + (showWarning ? 1 : 0),
          itemBuilder: (context, index) {
            if (showWarning && index == 0) {
              return _buildPremiumWarning(activeProducts.length, isDark);
            }
            final productIndex = showWarning ? index - 1 : index;
            return _buildProductCard(products[productIndex], isDark);
          },
        );
      },
    );
  }

  Widget _buildPremiumWarning(int activeCount, bool isDark) {
    return Container(
      margin: EdgeInsets.only(bottom: 20.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red.shade400, Colors.red.shade700],
        ),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(color: Colors.red.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white, size: 24.sp),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  'Premium Expired!',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15.sp),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            'Anda memiliki $activeCount iklan aktif. Karena status Premium sudah berakhir, kuota Anda kembali menjadi 1. Hanya 1 iklan terbaru Anda yang muncul di Marketplace publik. Mohon arsipkan iklan lainnya agar Marketplace tetap tertib.',
            style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 12.sp, height: 1.4),
          ),
          SizedBox(height: 12.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _showPremiumComingSoon,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.red.shade700,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
              ),
              child: const Text('Upgrade Lagi', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color, bool isDark, {String? subtitle}) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24.sp),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null) ...[
            SizedBox(height: 2.h),
            Text(
              subtitle,
              style: TextStyle(fontSize: 9.sp, color: Colors.grey, fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          SizedBox(height: 4.h),
          Text(
            title,
            style: TextStyle(fontSize: 11.sp, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(ProductModel product, bool isDark) {
    bool isClosed = product.status == ProductStatus.closed || 
                    (product.poDeadline != null && DateTime.now().isAfter(product.poDeadline!));

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[100]!),
        boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 15,
                offset: const Offset(0, 8),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push('/marketplace/detail/${product.id}'),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.all(12.w),
                  child: Row(
                    children: [
                      // Product Image
                      Stack(
                        children: [
                          CustomNetworkImage(
                            imageUrl: product.imageUrls.first,
                            width: 100.w,
                            height: 100.w,
                            borderRadius: 16.r,
                          ),
                          if (product.isSellerPremium)
                            Positioned(
                              top: 4.h,
                              left: 4.w,
                              child: Container(
                                padding: EdgeInsets.all(4.w),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [Colors.amber.shade400, Colors.orange.shade700],
                                  ),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4),
                                  ],
                                ),
                                child: Icon(Icons.stars_rounded, color: Colors.white, size: 12.sp),
                              ),
                            ),
                          if (isClosed)
                            Positioned.fill(
                              child: Container(
                                margin: EdgeInsets.all(12.w),
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.5),
                                  borderRadius: BorderRadius.circular(16.r),
                                ),
                                child: const Center(
                                  child: Text(
                                    'PO TUTUP',
                                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Text(
                                    product.category,
                                    style: TextStyle(fontSize: 10.sp, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const Spacer(),
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                                    decoration: BoxDecoration(
                                      color: product.isArchived
                                        ? Colors.amber.withOpacity(0.1)
                                        : (product.isActive ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1)),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    child: Text(
                                      product.isArchived ? 'Diarsipkan' : (product.isActive ? 'Aktif' : 'Nonaktif'),
                                      style: TextStyle(
                                        fontSize: 10.sp,
                                        color: product.isArchived
                                          ? Colors.amber.shade700
                                          : (product.isActive ? Colors.green : Colors.red),
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                ],
                              ),
                            SizedBox(height: 8.h),
                            Text(
                              product.name,
                              style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              _formatCurrency(product.price),
                              style: TextStyle(fontSize: 13.sp, color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
                            ),
                            SizedBox(height: 4.h),
                            Row(
                              children: [
                                Icon(Icons.visibility_outlined, size: 14.sp, color: Colors.grey),
                                SizedBox(width: 4.w),
                                Text('${product.viewCount} views', style: TextStyle(fontSize: 11.sp, color: Colors.grey)),
                                SizedBox(width: 12.w),
                                _buildOrderCountBadge(product, isDark),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // Action Buttons
                Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.02) : Colors.grey[50],
                        border: Border(top: BorderSide(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100]!))
                    ),
                    child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8.w,
                        runSpacing: -8.h, // Reduce vertical gap between wrapped buttons
                        children: [
                            if (product.isArchived)
                              TextButton.icon(
                                onPressed: () => _toggleArchive(product),
                                icon: Icon(Icons.unarchive_rounded, size: 16.sp),
                                label: Text('Aktifkan Kembali', style: TextStyle(fontSize: 12.sp)),
                                style: TextButton.styleFrom(foregroundColor: Colors.amber.shade700),
                              )
                            else ...[
                              if (isClosed)
                               TextButton.icon(
                                  onPressed: () => _showReopenDialog(product, isDark),
                                  icon: Icon(Icons.refresh_rounded, size: 16.sp),
                                  label: Text('Buka Kembali PO', style: TextStyle(fontSize: 12.sp)),
                                  style: TextButton.styleFrom(foregroundColor: Colors.green),
                              )
                              else
                               TextButton.icon(
                                  onPressed: () => _closePO(product),
                                  icon: Icon(Icons.close_rounded, size: 16.sp),
                                  label: Text('Tutup PO', style: TextStyle(fontSize: 12.sp)),
                                  style: TextButton.styleFrom(foregroundColor: Colors.blueGrey),
                              ),
                            ],
                            TextButton.icon(
                                onPressed: () => context.push('/marketplace/edit', extra: product),
                                icon: Icon(Icons.edit_outlined, size: 16.sp),
                                label: Text('Edit', style: TextStyle(fontSize: 12.sp)),
                                style: TextButton.styleFrom(foregroundColor: AppTheme.primaryColor),
                            ),
                            if (!product.isArchived)
                              TextButton.icon(
                                  onPressed: () => _toggleArchive(product),
                                  icon: Icon(Icons.archive_outlined, size: 16.sp),
                                  label: Text('Arsipkan', style: TextStyle(fontSize: 12.sp)),
                                  style: TextButton.styleFrom(foregroundColor: Colors.grey),
                              ),
                            TextButton.icon(
                                onPressed: () => _showDeleteConfirmation(product),
                                icon: Icon(Icons.delete_outline_rounded, size: 16.sp),
                                label: Text('Hapus', style: TextStyle(fontSize: 12.sp)),
                                style: TextButton.styleFrom(foregroundColor: Colors.red),
                            ),
                        ],
                    ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrderListItem(OrderListModel order, ProductModel product, bool isDark) {
      bool isNewSession = product.lastResetAt == null || order.createdAt.isAfter(product.lastResetAt!);

      return Container(
          margin: EdgeInsets.only(bottom: 12.h),
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(
                color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!,
                width: isNewSession ? 1.5 : 1,
              ),
          ),
          child: Row(
              children: [
                  Container(
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(
                          color: isNewSession ? AppTheme.primaryColor.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                          shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.person_outline, color: isNewSession ? AppTheme.primaryColor : Colors.grey, size: 20.sp),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                    order.buyerName,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp, color: isDark ? Colors.white : Colors.black87),
                                ),
                                if (!isNewSession) ...[
                                  SizedBox(width: 8.w),
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(4.r),
                                    ),
                                    child: Text('HISTORI', style: TextStyle(fontSize: 8.sp, color: Colors.grey, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                                'Pesan: ${product.name}',
                                style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                            ),
                          ],
                      ),
                  ),
                  Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                          Text(
                              '${order.quantity} Pcs',
                              style: TextStyle(fontWeight: FontWeight.bold, color: isNewSession ? AppTheme.primaryColor : Colors.grey, fontSize: 13.sp),
                          ),
                          Text(
                              DateFormat('dd MMM').format(order.createdAt),
                              style: TextStyle(fontSize: 10.sp, color: Colors.grey),
                          ),
                      ],
                  ),
              ],
          ),
      );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : Colors.black87,
        letterSpacing: -0.5,
      ),
    );
  }

  Widget _buildEmptyState(String message, bool isDark, {bool showButton = false}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_2_outlined, size: 64.sp, color: Colors.grey.withOpacity(0.5)),
          SizedBox(height: 16.h),
          Text(message, style: TextStyle(fontSize: 15.sp, color: Colors.grey)),
          if (showButton) ...[
            SizedBox(height: 24.h),
            ElevatedButton(
              onPressed: () => context.push('/marketplace/add'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
              child: const Text('Mulai Jualan / Berbagi', style: TextStyle(color: Colors.white)),
            ),
          ],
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

  Future<void> _toggleProductStatus(ProductModel product) async {
      try {
          final updated = product.copyWith(isActive: !product.isActive);
          await _firestoreService.updateProduct(_tenantId!, updated);
          if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(updated.isActive ? 'Iklan diaktifkan' : 'Iklan disembunyikan'))
              );
          }
      } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
  }

  Future<void> _closePO(ProductModel product) async {
      try {
          final updated = product.copyWith(status: ProductStatus.closed);
          await _firestoreService.updateProduct(_tenantId!, updated);
          if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pre-Order telah ditutup')));
          }
      } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
  }

  Future<void> _showReopenDialog(ProductModel product, bool isDark) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          left: 24.w,
          right: 24.w,
          top: 24.h,
          bottom: MediaQuery.of(context).padding.bottom + 24.h
        ),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40.w,
                  height: 4.h,
                  margin: EdgeInsets.only(bottom: 24.h),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              Text(
                'Buka Kembali Pre-Order',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              ),
              SizedBox(height: 8.h),
              Text(
                'Pilih bagaimana Anda ingin memulai kembali sesi PO ini.',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey),
              ),
              SizedBox(height: 24.h),

              // Option 1: Continue
              _buildDialogOption(
                icon: Icons.history_rounded,
                title: 'Lanjutkan PO Sebelumnya',
                subtitle: 'Histori pemesan tetap dihitung dalam sesi aktif.',
                color: Colors.blue,
                isDark: isDark,
                onTap: () {
                  context.pop();
                  _selectDateAndReopen(product, reset: false);
                },
              ),
              SizedBox(height: 12.h),

              // Option 2: Reset
              _buildDialogOption(
                icon: Icons.fiber_new_rounded,
                title: 'Buka PO Baru (Reset)',
                subtitle: 'Mulai pesanan dari 0. Pesanan lama masuk ke histori.',
                color: Colors.green,
                isDark: isDark,
                onTap: () {
                  context.pop();
                  _selectDateAndReopen(product, reset: true);
                },
              ),
              SizedBox(height: 8.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDialogOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 24.sp),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87)),
                  Text(subtitle, style: TextStyle(fontSize: 11.sp, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectDateAndReopen(ProductModel product, {required bool reset}) async {
    final DateTime now = DateTime.now();
    final DateTime initialDate = now.add(const Duration(days: 7));

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: now.add(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'PILIH BATAS WAKTU PO BARU',
      confirmText: 'BUKA PO',
      cancelText: 'BATAL',
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppTheme.primaryColor,
              brightness: isDark ? Brightness.dark : Brightness.light,
            ).copyWith(
              primary: AppTheme.primaryColor,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      // Set to end of day
      final deadline = DateTime(picked.year, picked.month, picked.day, 23, 59, 59);
      _reopenPO(product, reset: reset, deadline: deadline);
    }
  }

  Future<void> _reopenPO(ProductModel product, {required bool reset, required DateTime deadline}) async {
    try {
      final updated = product.copyWith(
        status: ProductStatus.open,
        poDeadline: deadline,
        lastResetAt: reset ? DateTime.now() : product.lastResetAt,
        pushedAt: DateTime.now(),
      );
      await _firestoreService.updateProduct(_tenantId!, updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(reset ? 'PO Baru telah dibuka (Hitungan Reset)' : 'PO telah dilanjutkan'))
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Future<void> _showDeleteConfirmation(ProductModel product) async {
      final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
              title: const Text('Hapus Iklan?'),
              content: const Text('Iklan ini akan dihapus secara permanen.'),
              actions: [
                  TextButton(onPressed: () => context.pop(false), child: const Text('Batal')),
                  TextButton(
                      onPressed: () => context.pop(true),
                      style: TextButton.styleFrom(foregroundColor: Colors.red),
                      child: const Text('Hapus'),
                  ),
              ],
          ),
      );

      if (confirm == true) {
          try {
              await _firestoreService.deleteProduct(_tenantId!, product.id);
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Iklan dihapus')));
          } catch (e) {
              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
          }
      }
  }

  Future<void> _handleNewPost() async {
    final user = UserService.instance.currentUser;
    if (user == null || _tenantId == null) return;

    setState(() => _isLoadingQuota = true);

    try {
      final isPremium = await _firestoreService.getUserGlobalPremiumStatus(user.id);
      final count = await _firestoreService.getUserProductsCount(_tenantId!, user.id);

      if (mounted) {
        setState(() => _isLoadingQuota = false);

        if (!isPremium && count >= 1) {
          _showPremiumComingSoon();
        } else {
          context.push('/marketplace/add');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingQuota = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengecek kuota: $e')),
        );
      }
    }
  }

  Future<void> _toggleArchive(ProductModel product) async {
    try {
      final user = UserService.instance.currentUser;
      if (user == null) return;

      // If unarchiving, check quota if not premium
      final bool isPremium = await _firestoreService.getUserGlobalPremiumStatus(user.id);
      if (product.isArchived && !isPremium) {
        final activeCount = await _firestoreService.getUserProductsCount(_tenantId!, user.id);
        if (activeCount >= 1) {
          _showPremiumComingSoon();
          return;
        }
      }

      final updated = product.copyWith(isArchived: !product.isArchived);
      await _firestoreService.updateProduct(_tenantId!, updated);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(updated.isArchived ? 'Iklan diarsipkan' : 'Iklan diaktifkan kembali'))
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  void _showPremiumComingSoon() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        padding: EdgeInsets.fromLTRB(24.w, 12.h, 24.w, 24.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40.w, height: 4.h, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2.r))),
            SizedBox(height: 24.h),
            Container(
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.stars_rounded, color: Colors.amber, size: 50.sp),
            ),
            SizedBox(height: 20.h),
            Text(
              'Batas Posting Tercapai',
              style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
            ),
            SizedBox(height: 12.h),
            Text(
              'Anda mencapai batas 1 Iklan Aktif. Arsipkan iklan lama untuk membuka yang baru, atau aktifkan Fitur Premium untuk posting sepuasnya.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.sp, color: Colors.grey[600], height: 1.5),
            ),
            SizedBox(height: 24.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.amber.shade700, Colors.orange.shade800],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20.r),
                boxShadow: [BoxShadow(color: Colors.orange.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
              ),
              child: Column(
                children: [
                  Text(
                  'UPGRADE PREMIUM',
                  style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w900, letterSpacing: 1),
                ),
                SizedBox(height: 8.h),
                Text(
                  'Posting produk tanpa batas, tampil lebih prioritas, dan nikmati fitur eksklusif lainnya!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 13.sp),
                ),
                ],
              ),
            ),
            SizedBox(height: 32.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                  foregroundColor: isDark ? Colors.white : Colors.black87,
                  elevation: 0,
                  padding: EdgeInsets.all(18.w),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                ),
                child: const Text('Mengerti', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
  void _checkAndEnforceAdQuota(bool isPremiumActive, int activeCount) {
    if (_isProcessingEnforcement || !mounted) return;
    
    if (!isPremiumActive && activeCount > 1) {
      _isProcessingEnforcement = true;
      debugPrint('🔴 [Enforcement] Triggered: Premium=$isPremiumActive, ActiveAds=$activeCount');
      
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _isProcessingEnforcement = false;
          return;
        }

        setState(() => _isLoadingQuota = true);
        
        try {
          final tId = _tenantId;
          final uId = _userId;
          
          if (tId != null && uId != null) {
            debugPrint('🔴 [Enforcement] Archiving all products for $uId in $tId...');
            await _firestoreService.archiveAllActiveProducts(tId, uId);
            debugPrint('🔴 [Enforcement] Archive complete!');
            
            if (mounted) {
              await _showEnforcementDialog();
            }
          }
        } catch (e) {
          debugPrint('🔴 [Enforcement] Error: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Gagal menertibkan iklan: $e'))
            );
          }
        } finally {
          if (mounted) {
            setState(() {
              _isLoadingQuota = false;
              _isProcessingEnforcement = false;
            });
          } else {
            _isProcessingEnforcement = false;
          }
        }
      });
    }
  }

  Future<void> _showEnforcementDialog() async {
    if (!mounted) return;
    
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
          title: Row(
            children: [
              Icon(Icons.auto_fix_high_rounded, color: Colors.amber, size: 28.sp),
              SizedBox(width: 12.w),
              Text('Penertiban Iklan', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            'Masa Premium Anda telah berakhir. Karena jumlah iklan aktif Anda melebihi batas gratis (1), sistem telah mengarsipkan semua iklan Anda untuk penyesuaian kuota.\n\nSilakan aktifkan kembali 1 iklan yang paling penting secara gratis di tab "Produk Saya".',
            style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white70 : Colors.black87, height: 1.5),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
              ),
              child: const Text('Saya Mengerti', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPremiumSection(bool isDark) {
    if (_userId == null) return const SizedBox.shrink();

    return StreamBuilder<UserModel?>(
      stream: _firestoreService.getUserStream(_tenantId!, _userId!),
      builder: (context, snapshot) {
        final user = snapshot.data;
        // Use global premium status from UserService for consistency
        final isPremium = UserService.instance.isPremiumActive;
        final endDate = user?.premiumEndDate;
        final package = user?.premiumPackage;

        return Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isPremium 
                  ? [Colors.amber.shade700, Colors.orange.shade800]
                  : [Colors.grey.shade700, Colors.grey.shade900],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: (isPremium ? Colors.orange : Colors.black).withOpacity(0.3),
                blurRadius: 15,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isPremium ? Icons.stars_rounded : Icons.star_outline_rounded,
                      color: Colors.white,
                      size: 20.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Status Premium Pasar',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          isPremium ? 'Akun Penjual PRO' : 'Akun Penjual Regular',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.9),
                            fontSize: 11.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (isPremium)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        package ?? 'PRO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: 20.h),
              const Divider(color: Colors.white24),
              SizedBox(height: 16.h),
              if (isPremium) ...[
                _buildPremiumInfoRow(
                  Icons.calendar_today_rounded,
                  'Masa Aktif Hingga',
                  endDate != null 
                      ? DateFormat('dd MMM yyyy').format(endDate)
                      : 'Selamanya',
                ),
                SizedBox(height: 12.h),
                _buildPremiumInfoRow(
                  Icons.verified_user_rounded,
                  'Manfaat Aktif',
                  'Kapasitas Iklan Tak Terbatas & Label Bintang',
                ),
              ] else
                Text(
                  'Aktifkan Premium Pasar untuk beriklan tanpa batas, mendapatkan label bintang, dan performa jualan lebih tinggi.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.8),
                    fontSize: 13.sp,
                    height: 1.4,
                  ),
                ),
              SizedBox(height: 20.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    _showPremiumManagementDialog(user);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: isPremium ? Colors.orange.shade900 : Colors.black87,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                    padding: EdgeInsets.symmetric(vertical: 14.h),
                    elevation: 0,
                  ),
                  child: Text(
                    isPremium ? 'Kelola Langganan' : 'Daftar Premium Pasar',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }



  Widget _buildLockedAnalytics(bool isDark) {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.analytics_rounded, color: Colors.amber[700], size: 40.sp),
          ),
          SizedBox(height: 20.h),
          Text(
            'Analisis Terkunci',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            'Buka fitur Analisis Performa Iklan untuk memantau trafik, pesanan, dan potensi omzet secara real-time.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.sp,
              color: isDark ? Colors.white70 : Colors.grey[600],
              height: 1.5,
            ),
          ),
          SizedBox(height: 24.h),
          
          // Blurred Mock Analytics Preview
          ClipRRect(
            borderRadius: BorderRadius.circular(16.r),
            child: Stack(
              children: [
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    height: 120.h,
                    width: double.infinity,
                    color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
                    child: GridView.count(
                      padding: EdgeInsets.all(12.w),
                      crossAxisCount: 2,
                      mainAxisSpacing: 8.w,
                      crossAxisSpacing: 8.w,
                      childAspectRatio: 2,
                      children: List.generate(4, (_) => Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      )),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Center(
                    child: Icon(Icons.lock_outline_rounded, color: Colors.amber[700], size: 32.sp),
                  ),
                ),
              ],
            ),
          ),
          
          SizedBox(height: 24.h),
          ElevatedButton.icon(
            onPressed: () {
              final user = UserService.instance.currentUser;
              if (user != null) _showPremiumManagementDialog(user);
            },
            icon: const Icon(Icons.stars_rounded),
            label: const Text('Aktifkan Premium Pasar'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber[700],
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 2.h),
          child: Icon(icon, color: Colors.white60, size: 14.sp),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: Colors.white70, 
                fontSize: 11.sp,
              ),
              children: [
                TextSpan(text: '$label: '),
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Colors.white, 
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showPremiumManagementDialog(UserModel? user) {
    if (user == null) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(32.r),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with Gradient
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: 32.h),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.amber.shade600, Colors.orange.shade800],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.stars_rounded, color: Colors.white, size: 40.sp),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Upgrade ke Penjual PRO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Lariskan dagangan Anda sekarang',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 13.sp,
                        ),
                      ),
                    ],
                  ),
                ),

                // Benefits List
                Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Manfaat yang Anda dapatkan:',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      _buildBenefitItem(Icons.campaign_rounded, 'Kapasitas Iklan Tak Terbatas', isDark),
                      _buildBenefitItem(Icons.verified_rounded, 'Label Bintang "Verified Seller"', isDark),
                      _buildBenefitItem(Icons.trending_up_rounded, 'Prioritas Tampil di Marketplace', isDark),
                      _buildBenefitItem(Icons.analytics_rounded, 'Statistik Penjualan Mendalam', isDark),
                    ],
                  ),
                ),

                // Simulated & Real IAP Options
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  child: FutureBuilder<List<ProductDetails>>(
                    future: IAPService.instance.getProducts({
                      'pasarpro_monthly',
                      'pasarpro_yearly',
                    }),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                        return Center(
                          child: Column(
                            children: [
                              Icon(Icons.error_outline_rounded, color: Colors.red, size: 40.sp),
                              SizedBox(height: 12.h),
                              Text(
                                'Layanan Google Play tidak tersedia saat ini.',
                                style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 13.sp),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(height: 8.h),
                              TextButton(
                                onPressed: () => setState(() {}),
                                child: Text('Coba Lagi', style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        );
                      }

                      final products = snapshot.data!;
                      return Column(
                        children: products.map((product) {
                          final isYearly = product.id.contains('yearly');
                          return Padding(
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: _buildPremiumOption(
                              title: product.title,
                              price: product.price,
                              isSelected: false,
                              isDark: isDark,
                              isBestValue: isYearly,
                              onTap: () {
                                Navigator.pop(context);
                                IAPService.instance.buyNonConsumable(product);
                              },
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),
                
                SizedBox(height: 24.h),
                
                // Footer
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                ),
                
                if (UserService.instance.isPremiumActive)
                  Padding(
                    padding: EdgeInsets.only(bottom: 16.h),
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _updatePremiumStatus(0, null);
                      },
                      child: Text(
                        'Nonaktifkan Premium (Debug)',
                        style: TextStyle(color: Colors.red.shade300, fontSize: 11.sp),
                      ),
                    ),
                  ),
                
                SizedBox(height: 16.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBenefitItem(IconData icon, String text, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        children: [
          Icon(icon, color: Colors.amber.shade700, size: 18.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.sp,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumOption({
    required String title,
    required String price,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
    bool isBestValue = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          border: Border.all(
            color: isBestValue ? Colors.amber.shade700 : (isDark ? Colors.white12 : Colors.grey.shade300),
            width: isBestValue ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(16.r),
          color: isBestValue ? (isDark ? Colors.amber.withOpacity(0.05) : Colors.amber.shade50) : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.sp,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isBestValue) ...[
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade700,
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Text(
                            'HEMAT',
                            style: TextStyle(color: Colors.white, fontSize: 9.sp, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          price,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: isDark ? Colors.white60 : Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: Colors.amber.shade700, size: 16.sp),
          ],
        ),
      ),
    );
  }

  Future<void> _updatePremiumStatus(int days, String? package, {bool isAutoRenewing = true}) async {
    if (!mounted || _userId == null || _tenantId == null) return;
    
    // Optimistic UI update
    final isActivating = days > 0;
    final endDate = isActivating ? DateTime.now().add(Duration(days: days)) : null;
    
    setState(() {
      _isLoadingQuota = true;
    });

    try {
      await _firestoreService.updateUser(_tenantId!, _userId!, {
        'isPremium': isActivating,
        'premiumEndDate': endDate != null ? Timestamp.fromDate(endDate) : null,
        'premiumPackage': package,
        'isAutoRenewing': isActivating ? isAutoRenewing : false,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isActivating ? 'Selamat! Akun Anda kini menjadi $package!' : 'Status Premium dinonaktifkan'),
            backgroundColor: isActivating ? AppTheme.successColor : Colors.grey.shade700,
          )
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoadingQuota = false);
    }
  }

  Widget _buildProductOrderProgressCard(ProductModel product, List<OrderListModel> allOrders, bool isDark) {
    final sessionStart = product.lastResetAt ?? product.createdAt;
    final activeOrders = allOrders.where((o) => o.productId == product.id && o.createdAt.isAfter(sessionStart)).toList();
    final totalQty = activeOrders.fold(0, (sum, item) => sum + item.quantity);
    final buyersCount = activeOrders.map((o) => o.buyerId).toSet().length;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomNetworkImage(imageUrl: product.imageUrls.first, width: 40.w, height: 40.w, borderRadius: 8.r),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('$buyersCount Pemesan • $totalQty Pcs', style: TextStyle(fontSize: 11.sp, color: Colors.grey)),
                  ],
                ),
              ),
              if (product.poDeadline != null)
                _buildDeadlineBadge(product.poDeadline!, product.isPOOpen),
            ],
          ),
          if (product.minOrder != null && product.minOrder! > 0) ...[
            SizedBox(height: 12.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(4.r),
              child: LinearProgressIndicator(
                value: (totalQty / product.minOrder!).clamp(0.0, 1.0),
                backgroundColor: isDark ? Colors.white10 : Colors.grey[200],
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
                minHeight: 6.h,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeadlineBadge(DateTime deadline, bool isOpen) {
    final diff = deadline.difference(DateTime.now());
    String text;
    Color color = isOpen ? Colors.redAccent : Colors.grey;
    
    if (!isOpen || diff.isNegative) {
      text = 'Tutup';
    } else if (diff.inDays > 0) {
      text = '${diff.inDays}hr';
    } else {
      text = '${diff.inHours}jm';
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8.r)),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10.sp)),
    );
  }

  Widget _buildOrderCountBadge(ProductModel product, bool isDark) {
    return StreamBuilder<List<OrderListModel>>(
      stream: _firestoreService.getProductOrdersStream(_tenantId!, product.id),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) return const SizedBox.shrink();
        final sessionStart = product.lastResetAt ?? product.createdAt;
        final count = snapshot.data!.where((o) => o.createdAt.isAfter(sessionStart)).length;
        if (count == 0) return const SizedBox.shrink();
        
        return Container(
          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
          decoration: BoxDecoration(color: AppTheme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6.r)),
          child: Row(
            children: [
              Icon(Icons.people_outline, size: 12.sp, color: AppTheme.primaryColor),
              SizedBox(width: 2.w),
              Text('$count', style: TextStyle(fontSize: 10.sp, color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
            ],
          ),
        );
      },
    );
  }
}
