import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/presentation/widgets/inactive_notice_sheet.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';

class MarketplaceListPage extends StatefulWidget {
  const MarketplaceListPage({super.key});

  @override
  State<MarketplaceListPage> createState() => _MarketplaceListPageState();
}

class _MarketplaceListPageState extends State<MarketplaceListPage> {
  final _firestoreService = FirestoreService();
  bool _isLoadingQuota = false;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  String? get _tenantId => TenantService.instance.currentTenantId;

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Pasar Anggota'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(70.h),
          child: _buildSearchBar(isDark),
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

          // 2. Mesh Gradient Effects (Decorative Blurs)
          Positioned(
            top: -100.h,
            left: -100.w,
            child: _buildBlurCircle(300.w, AppTheme.primaryColor.withOpacity(0.4)),
          ),
          Positioned(
            top: 50.h,
            right: -50.w,
            child: _buildBlurCircle(200.w, AppTheme.secondaryColor.withOpacity(0.3)),
          ),

          // Content
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: _buildProductList(isDark),
                ),
              ],
            ),
          ),
          
          // Bottom Action Buttons
          Positioned(
            bottom: 24.h,
            right: 24.w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: Icons.shopping_bag_rounded,
                  isDark: isDark,
                  onTap: () => context.push('/marketplace/my-orders'),
                  label: 'Pesanan Saya',
                ),
                SizedBox(height: 12.h),
                _buildActionButton(
                  icon: Icons.inventory_2_rounded,
                  isDark: isDark,
                  onTap: () => context.push('/marketplace/my-items'),
                  label: 'Iklan Saya',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
    String? label,
    String? tooltip,
    bool isPrimary = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30.r),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: label != null ? 20.w : 14.w,
            vertical: 14.w,
          ),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.15) : Colors.white,
            borderRadius: BorderRadius.circular(30.r),
            border: Border.all(
              color: isDark ? Colors.white.withOpacity(0.2) : AppTheme.primaryColor.withOpacity(0.2),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.4 : 0.12),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon, 
                size: 24.sp, 
                color: isDark ? Colors.white : AppTheme.primaryColor,
              ),
              if (label != null) ...[
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: isDark ? Colors.white : AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14.sp,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar(bool isDark) {
    return Container(
      margin: EdgeInsets.fromLTRB(24.w, 4.h, 24.w, 16.h),
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.1) : Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.2) : AppTheme.primaryColor.withOpacity(0.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        style: TextStyle(
          fontSize: 14.sp, 
          color: isDark ? Colors.white : Colors.black87,
        ),
        decoration: InputDecoration(
          hintText: 'Cari produk atau jasa...',
          hintStyle: TextStyle(
            color: isDark ? Colors.white.withOpacity(0.6) : Colors.grey[500], 
            fontSize: 13.sp,
          ),
          prefixIcon: Icon(
            Icons.search_rounded, 
            color: isDark ? Colors.white.withOpacity(0.8) : AppTheme.primaryColor, 
            size: 20.sp,
          ),
          suffixIcon: _searchQuery.isNotEmpty 
              ? IconButton(
                  icon: Icon(
                    Icons.clear_rounded, 
                    size: 18.sp, 
                    color: isDark ? Colors.white : Colors.grey,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 10.h),
        ),
      ),
    );
  }

  Widget _buildProductList(bool isDark) {
    return StreamBuilder<List<ProductModel>>(
      stream: _firestoreService.getProductsStream(_tenantId!),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(24.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline_rounded, color: Colors.red, size: 64.sp),
                  SizedBox(height: 16.h),
                  Text('Terjadi kesalahan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp, color: isDark ? Colors.white : Colors.black87)),
                  SizedBox(height: 8.h),
                  Text(snapshot.error.toString(), textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 13.sp)),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
        }

        final allProducts = (snapshot.data ?? []).where((p) => !p.isArchived && p.isPOOpen).toList();
        
        // Filter by search query if present
        final products = _searchQuery.isEmpty 
            ? allProducts 
            : allProducts.where((p) => 
                p.name.toLowerCase().contains(_searchQuery.toLowerCase()) || 
                p.sellerName.toLowerCase().contains(_searchQuery.toLowerCase())).toList();

        if (products.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.storefront_rounded, size: 100.sp, color: Colors.grey.withOpacity(0.3)),
                SizedBox(height: 16.h),
                Text(
                  'Belum ada postingan',
                  style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                Text(
                  'Cari di kategori lain atau buat postingan baru',
                  style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                ),
              ],
            ),
          );
        }

        const int adInterval = 6;
        final int totalCount = products.length + (products.length / adInterval).floor();

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 100.h),
          physics: const BouncingScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.65,
            crossAxisSpacing: 14.w,
            mainAxisSpacing: 14.h,
          ),
          itemCount: totalCount,
          itemBuilder: (context, index) {
            if (index > 0 && (index + 1) % (adInterval + 1) == 0) {
              return Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: NativeAdWidget(
                  factoryId: 'cardFactory',
                  height: double.infinity,
                  margin: EdgeInsets.all(8.w),
                ),
              );
            }

            final int productIndex = index - (index / (adInterval + 1)).floor();
            if (productIndex >= products.length) return const SizedBox.shrink();
            
            return _buildProductCard(products[productIndex], isDark);
          },
        );
      },
    );
  }

  Widget _buildProductCard(ProductModel product, bool isDark) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return TweenAnimationBuilder(
      duration: const Duration(milliseconds: 300),
      tween: Tween<double>(begin: 0, end: 1),
      builder: (context, value, child) {
        return Opacity(opacity: value, child: Transform.scale(scale: 0.95 + (0.05 * value), child: child));
      },
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: InkWell(
          onTap: () => context.push('/marketplace/detail/${product.id}'),
          borderRadius: BorderRadius.circular(20.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Section
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: product.imageUrls.isNotEmpty
                          ? Image.network(
                              product.imageUrls.first,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  _buildPlaceholderImage(),
                            )
                          : _buildPlaceholderImage(),
                    ),
                  ),
                  if (product.isSellerPremium)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.amber.shade400, Colors.orange.shade700],
                        ),
                        borderRadius: BorderRadius.circular(8.r),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.stars_rounded, color: Colors.white, size: 10.sp),
                          SizedBox(width: 4.w),
                          Text(
                            'PREMIUM',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 8.sp,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Transaction Type Badge
                Positioned(
                  top: product.isSellerPremium ? 35.h : 8,
                  left: 8,
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(10.r),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Text(
                            _getTypeLabel(product.transactionType),
                            style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (product.isVerified)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: EdgeInsets.all(4.w),
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: Icon(Icons.verified_rounded, color: Colors.blue, size: 16.sp),
                      ),
                    ),
                ],
              ),
              
              // Info Section
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(12.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                          height: 1.2,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        product.transactionType == MarketplaceTransactionType.free 
                            ? 'GRATIS' 
                            : currencyFormat.format(product.price),
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: product.transactionType == MarketplaceTransactionType.free 
                              ? Colors.green 
                              : AppTheme.primaryColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 8.r,
                            backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                            child: Icon(Icons.person, size: 10.sp, color: AppTheme.primaryColor),
                          ),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              product.sellerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.sp, color: Colors.grey, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getTypeLabel(MarketplaceTransactionType type) {
    switch (type) {
      case MarketplaceTransactionType.sell: return 'DJUAL';
      case MarketplaceTransactionType.service: return 'JASA';
      case MarketplaceTransactionType.jastip: return 'JASTIP';
      case MarketplaceTransactionType.barter: return 'BARTER';
      case MarketplaceTransactionType.free: return 'GRATIS';
    }
  }

  Widget _buildPlaceholderImage() {
    return Container(
      color: Colors.grey[200],
      child: Center(
        child: Icon(Icons.image_not_supported_rounded, color: Colors.grey[400], size: 40.sp),
      ),
    );
  }

  Future<void> _handleNewPost() async {
    final user = UserService.instance.currentUser;
    if (user == null || _tenantId == null) return;

    if (!user.isActive) {
      InactiveNoticeSheet.show(context, 'beriklan di Marketplace');
      return;
    }

    setState(() => _isLoadingQuota = true);

    try {
      final count = await _firestoreService.getUserProductsCount(_tenantId!, user.id);
      
      if (mounted) {
        setState(() => _isLoadingQuota = false);
        
        final isPremium = user.isPremiumActive;
        
        if (!isPremium && count >= 3) {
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

  void _showPremiumComingSoon() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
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
              style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12.h),
            Text(
              'Anda mencapai batas 3 PO Aktif. Selesaikan PO lama untuk membuka yang baru, atau nantikan fitur Unlimited PO.',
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
                    'FITUR UNLIMITED PO',
                    style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.w900, letterSpacing: 1),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Segera hadir untuk memudahkan Anda berjualan lebih banyak produk sekaligus!',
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
                  backgroundColor: Colors.grey.shade100,
                  foregroundColor: Colors.black87,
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

  Widget _buildBlurCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(color: Colors.transparent),
        ),
      ),
    );
  }
}
