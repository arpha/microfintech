import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:flutter/services.dart'; // Copy Clipboard
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/presentation/pages/marketplace/widgets/image_gallery_viewer.dart';
import 'package:microfintech/data/models/order_list_model.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';

class ProductDetailPage extends StatefulWidget {
  final String productId;
  const ProductDetailPage({super.key, required this.productId});

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  final _firestoreService = FirestoreService();
  bool _isLoading = false;
  int _currentImageIndex = 0;

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;
  late Stream<ProductModel?> _productStream;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    if (_tenantId != null) {
      _productStream = _firestoreService.getProductStream(_tenantId!, widget.productId);
      _firestoreService.incrementProductViewCount(_tenantId!, widget.productId);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _chatSeller(ProductModel product) async {
    final String cleanPhone = product.sellerPhone.replaceAll(RegExp(r'\D'), '');
    String phone = cleanPhone;
    if (phone.startsWith('0')) {
      phone = '62${phone.substring(1)}';
    }

    String message = '';
    switch (product.transactionType) {
      case MarketplaceTransactionType.sell:
        message = 'Halo ${product.sellerName}, saya tertarik dengan barang "${product.name}" yang dipajang di Marketplace Warga. Apakah masih ada?';
        break;
      case MarketplaceTransactionType.service:
        message = 'Halo ${product.sellerName}, saya ingin tanya-tanya tentang jasa "${product.name}" yang dipajang di Marketplace Warga.';
        break;
      case MarketplaceTransactionType.jastip:
        message = 'Halo ${product.sellerName}, saya mau titip "${product.name}" dong yang dipajang di Marketplace Warga.';
        break;
      case MarketplaceTransactionType.barter:
        message = 'Halo ${product.sellerName}, saya mau ajak barter untuk "${product.name}" yang dipajang di Marketplace Warga.';
        break;
      case MarketplaceTransactionType.free:
        message = 'Halo ${product.sellerName}, saya berminat dengan "${product.name}" yang dibagikan gratis di Marketplace Warga. Apakah masih tersedia?';
        break;
    }

    final String url = 'whatsapp://send?phone=$phone&text=${Uri.encodeComponent(message)}';
    final String fallbackUrl = 'https://wa.me/$phone?text=${Uri.encodeComponent(message)}';

    try {
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      } else {
        await launchUrl(Uri.parse(fallbackUrl), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tidak dapat membuka WhatsApp: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: StreamBuilder<ProductModel?>(
        stream: _productStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
          }

          if (!snapshot.hasData || snapshot.data == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Detail Produk')),
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.search_off_rounded, size: 60.sp, color: Colors.grey),
                    SizedBox(height: 16.h),
                    const Text('Produk tidak ditemukan atau telah dihapus'),
                  ],
                ),
              ),
            );
          }

          final product = snapshot.data!;
          final isMyProduct = product.sellerId == _currentUser?.id;

          return Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
                    : [const Color(0xFFF8FAFC), const Color(0xFFFFFFFF)],
              ),
            ),
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      _buildAppBar(product, isMyProduct),
                      if (product.transactionType == MarketplaceTransactionType.sell || 
                          product.transactionType == MarketplaceTransactionType.jastip)
                        SliverToBoxAdapter(child: _buildPOHeader(product, isDark)),
                      
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildMainInfoCard(product, isDark),
                              SizedBox(height: 16.h),
                              _buildDescriptionCard(product, isDark),
                              SizedBox(height: 16.h),
                              _buildSellerCard(product, isDark),
                              SizedBox(height: 16.h),
                              if (product.transactionType == MarketplaceTransactionType.sell || 
                                  product.transactionType == MarketplaceTransactionType.jastip)
                                _buildOrderListCard(product, isMyProduct, isDark),
                              SizedBox(height: 100.h),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildBottomAction(product, isMyProduct, isDark),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppBar(ProductModel product, bool isMyProduct) {
    return SliverAppBar(
      expandedHeight: 350.h,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      leadingWidth: 70.w,
      leading: Center(
        child: Padding(
          padding: EdgeInsets.only(left: 16.w),
          child: GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.3),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 18.sp,
                ),
              ),
            ),
          ),
        ),
      ),
      actions: [
        if (isMyProduct) ...[
          Center(
            child: IconButton(
              icon: Icon(Icons.edit_rounded, color: Colors.white, size: 20.sp),
              onPressed: () async {
                final result = await context.push('/marketplace/edit', extra: product);
                if (result == true && mounted) setState(() {});
              },
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withOpacity(0.3),
                minimumSize: Size(40.w, 40.w),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Center(
            child: IconButton(
              icon: Icon(Icons.delete_rounded, color: Colors.redAccent, size: 20.sp),
              onPressed: () => _deleteConfirmation(product),
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withOpacity(0.3),
                minimumSize: Size(40.w, 40.w),
              ),
            ),
          ),
          SizedBox(width: 16.w),
        ],
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.zoomBackground],
        background: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: product.imageUrls.length,
              onPageChanged: (index) => setState(() => _currentImageIndex = index),
              itemBuilder: (context, index) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Navigator.push(
                      context,
                      PageRouteBuilder(
                        opaque: false,
                        barrierDismissible: true,
                        pageBuilder: (_, __, ___) => ImageGalleryViewer(
                          productId: product.id,
                          imageUrls: product.imageUrls,
                          initialIndex: index,
                        ),
                      ),
                    );
                  },
                  child: Hero(
                    tag: 'product_${product.id}_$index',
                    child: CustomNetworkImage(
                      imageUrl: product.imageUrls[index],
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              },
            ),
            // Gradient Overlay (Wrapped with IgnorePointer to allow touches to pass through)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.4),
                      Colors.transparent,
                      Colors.black.withOpacity(0.6),
                    ],
                    stops: const [0.0, 0.4, 1.0],
                  ),
                ),
              ),
            ),
            // Indicators
            if (product.imageUrls.length > 1)
              Positioned(
                bottom: 24,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: product.imageUrls.asMap().entries.map((entry) {
                    final isSelected = _currentImageIndex == entry.key;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: isSelected ? 24.w : 6.w,
                      height: 6.w,
                      margin: EdgeInsets.symmetric(horizontal: 4.w),
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.white : Colors.white.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPOHeader(ProductModel product, bool isDark) {
    if (product.poDeadline == null) return const SizedBox.shrink();
    
    final isOpen = product.isPOOpen;
    final deadline = product.poDeadline!;
    final diff = deadline.difference(DateTime.now());
    
    Color color = isOpen ? Colors.redAccent : Colors.grey;
    String text;
    
    if (!isOpen) { 
      text = 'PESANAN DITUTUP';
    } else if (diff.inDays > 0) {
      text = 'BERAKHIR DALAM: ${diff.inDays} HARI';
    } else {
      text = 'BERAKHIR DALAM: ${diff.inHours} JAM';
    }

    return Column(
      children: [
        Container(
          margin: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 0),
          padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.timer_rounded, color: color, size: 20.sp),
              SizedBox(width: 8.w),
              Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 13.sp, letterSpacing: 0.5)),
            ],
          ),
        ),
        if (product.estimatedDelivery != null && product.estimatedDelivery!.isNotEmpty)
          Container(
            margin: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 0),
            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.local_shipping_outlined, color: AppTheme.primaryColor, size: 20.sp),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Estimasi Pengiriman', style: TextStyle(fontSize: 10.sp, color: Colors.grey, fontWeight: FontWeight.bold)),
                      SizedBox(height: 2.h),
                      Text(product.estimatedDelivery!, style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMainInfoCard(ProductModel product, bool isDark) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Container(
      padding: EdgeInsets.all(20.w),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      product.category,
                      style: TextStyle(color: AppTheme.primaryColor, fontSize: 11.sp, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (product.isSellerPremium) ...[
                    SizedBox(width: 8.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.amber.shade400, Colors.orange.shade700],
                        ),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.stars_rounded, color: Colors.white, size: 12.sp),
                          SizedBox(width: 4.w),
                          Text(
                            'PREMIUM',
                            style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              Row(
                children: [
                  Icon(Icons.visibility_outlined, size: 14.sp, color: Colors.grey),
                  SizedBox(width: 4.w),
                  Text('${product.viewCount} kali dilihat', style: TextStyle(color: Colors.grey, fontSize: 11.sp)),
                ],
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Text(
            product.name,
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : Colors.black87,
              height: 1.2,
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            product.transactionType == MarketplaceTransactionType.free
                ? 'GRATIS'
                : currencyFormat.format(product.price),
            style: TextStyle(
              fontSize: 24.sp,
              color: product.transactionType == MarketplaceTransactionType.free ? Colors.green : AppTheme.primaryColor,
              fontWeight: FontWeight.w900,
            ),
          ),
          if (product.locationInfo != null && product.locationInfo!.isNotEmpty) ...[
            SizedBox(height: 16.h),
            Row(
              children: [
                Icon(Icons.location_on_rounded, color: Colors.redAccent, size: 16.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    product.locationInfo!,
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDescriptionCard(ProductModel product, bool isDark) {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Deskripsi Produk', isDark),
          SizedBox(height: 12.h),
          Text(
            product.description,
            style: TextStyle(
              fontSize: 14.sp,
              color: isDark ? Colors.white70 : Colors.black87,
              height: 1.5,
            ),
          ),
          if (product.transactionType == MarketplaceTransactionType.barter && product.barterRequirements != null) ...[
            SizedBox(height: 16.h),
            _buildSectionTitle('Ingin Barter Dengan:', isDark),
            SizedBox(height: 8.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: Colors.orange.withOpacity(0.2)),
              ),
              child: Text(
                product.barterRequirements!,
                style: TextStyle(fontSize: 14.sp, color: Colors.orange[800], fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSellerCard(ProductModel product, bool isDark) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
      ),
      child: Row(
        children: [
          Container(
            width: 50.w,
            height: 50.w,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2), width: 2),
            ),
            child: product.sellerPhotoUrl != null 
              ? CustomNetworkImage(
                  imageUrl: product.sellerPhotoUrl!,
                  isCircle: true,
                )
              : Center(
                  child: Text(
                    product.sellerName[0], 
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                  ),
                ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product.sellerName,
                        style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (product.isVerified) ...[
                      SizedBox(width: 4.w),
                      Icon(Icons.verified_rounded, color: Colors.blue, size: 14.sp),
                    ],
                  ],
                ),
                Text('Warga / Penjual', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _chatSeller(product),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.primaryColor,
              backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
            child: const Text('Profil'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderListCard(ProductModel product, bool isMyProduct, bool isDark) {
    return StreamBuilder<List<OrderListModel>>(
      stream: _firestoreService.getProductOrdersStream(_tenantId!, product.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: Column(
                children: [
                  Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 40.sp),
                  SizedBox(height: 8.h),
                  Text('Gagal memuat pesanan: ${snapshot.error}', 
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.redAccent, fontSize: 12.sp)),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: const CircularProgressIndicator(),
            ),
          );
        }

        final allOrders = snapshot.data ?? [];
        final sessionStart = product.lastResetAt ?? product.createdAt;
        
        // Filter only orders from current session
        final orders = allOrders.where((o) => o.createdAt.isAfter(sessionStart)).toList();
        
        final totalQty = orders.fold(0, (sum, item) => sum + item.quantity);
        final progress = product.minOrder != null && product.minOrder! > 0 
            ? totalQty / product.minOrder! 
            : 0.0;

        return Container(
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(24.r),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildSectionTitle('List Pesanan (${orders.length})', isDark),
                  const Spacer(),
                  if (isMyProduct && orders.isNotEmpty)
                    IconButton(
                      icon: Icon(Icons.copy_rounded, size: 20.sp, color: AppTheme.primaryColor),
                      onPressed: () => _copyRecapToClipboard(product, orders),
                      tooltip: 'Salin Rekap',
                    ),
                ],
              ),
              if (product.minOrder != null) ...[
                SizedBox(height: 12.h),
                Stack(
                  children: [
                    Container(height: 8.h, width: double.infinity, decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(4.r))),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      height: 8.h,
                      width: 1.sw * progress.clamp(0.0, 1.0),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
                        borderRadius: BorderRadius.circular(4.r),
                        boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2))],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('$totalQty Dipesan', style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                    Text('Target: ${product.minOrder}', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                  ],
                ),
              ],
              SizedBox(height: 20.h),
              
              if (orders.isEmpty)
                Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 20.h),
                    child: Column(
                      children: [
                        Icon(Icons.shopping_cart_outlined, color: Colors.grey.withOpacity(0.3), size: 40.sp),
                        SizedBox(height: 8.h),
                        const Text('Belum ada pesanan', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: orders.length,
                  separatorBuilder: (_, __) => Divider(height: 24.h, color: Colors.grey.withOpacity(0.1)),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final isMyOrder = order.buyerId == _currentUser?.id;
                    
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 18.r,
                          backgroundColor: isMyOrder ? AppTheme.primaryColor : Colors.grey[200],
                          child: Text((index + 1).toString(), style: TextStyle(fontSize: 12.sp, color: isMyOrder ? Colors.white : Colors.grey[700], fontWeight: FontWeight.bold)),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${order.buyerName} - ${order.quantity} pcs',
                                style: TextStyle(fontSize: 14.sp, fontWeight: isMyOrder ? FontWeight.bold : FontWeight.w500, color: isDark ? Colors.white : Colors.black87),
                              ),
                              if (order.notes != null)
                                Text('Catatan: ${order.notes}', style: TextStyle(fontSize: 12.sp, color: Colors.grey, fontStyle: FontStyle.italic)),
                            ],
                          ),
                        ),
                        if (isMyOrder)
                          IconButton(
                            icon: Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 20.sp),
                            onPressed: () => _cancelOrderConfirmation(product, order),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomAction(ProductModel product, bool isMyProduct, bool isDark) {
    return Container(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h + ScreenUtil().bottomBarHeight),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.4 : 0.1),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: isMyProduct ? _buildOwnerActions(product) : _buildBuyerActions(product),
    );
  }

  Widget _buildOwnerActions(ProductModel product) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _showBroadcastTeaser(),
            icon: const Icon(Icons.campaign_rounded),
            label: const Text('Broadcast'),
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              side: const BorderSide(color: AppTheme.primaryColor),
              foregroundColor: AppTheme.primaryColor,
            ),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
              gradient: LinearGradient(
                colors: product.isPOOpen 
                    ? [Colors.redAccent, Colors.red.shade700] 
                    : [Colors.green, Colors.green.shade700],
              ),
            ),
            child: ElevatedButton.icon(
              onPressed: () => _togglePOStatus(product),
              icon: Icon(product.isPOOpen ? Icons.lock_rounded : Icons.lock_open_rounded),
              label: Text(product.isPOOpen ? 'Tutup PO' : 'Buka Kembali'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(vertical: 16.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBuyerActions(ProductModel product) {
    if (!product.isPOOpen) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.grey,
            padding: EdgeInsets.symmetric(vertical: 16.h),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
          ),
          child: const Text('PESANAN TELAH DITUTUP', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        ),
      );
    }

    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.1),
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: IconButton(
            onPressed: () => _chatSeller(product),
            icon: Icon(Icons.chat_bubble_rounded, color: Colors.green, size: 24.sp),
            padding: EdgeInsets.all(16.w),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
              gradient: const LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
              boxShadow: [BoxShadow(color: AppTheme.primaryColor.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: ElevatedButton.icon(
              onPressed: () => _showJoinPODialog(product),
              icon: const Icon(Icons.edit_note_rounded),
              label: const Text('IKUT PESAN (TULIS LIST)', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.symmetric(vertical: 16.h),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.w800,
        color: isDark ? Colors.white : Colors.black87,
        letterSpacing: -0.5,
      ),
    );
  }

  void _showBroadcastTeaser() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Fitur Premium'),
        content: const Text('Fitur Broadcast Notifikasi PO ke seluruh warga akan segera hadir!'),
        actions: [TextButton(onPressed: () => context.pop(), child: const Text('OK'))],
      ),
    );
  }

  Future<void> _togglePOStatus(ProductModel product) async {
    if (product.isPOOpen) {
      // Menutup PO
      await _firestoreService.updateProduct(_tenantId!, product.copyWith(status: ProductStatus.closed));
      if (mounted) setState(() {});
    } else {
      // Membuka Kembali PO - Perlu Deadline Baru
      final pickedDate = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 3)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 30)),
        helpText: 'Pilih Batas Waktu Baru (Close PO)',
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

      if (pickedDate != null && mounted) {
        final pickedTime = await showTimePicker(
          context: context,
          initialTime: const TimeOfDay(hour: 23, minute: 59),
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

        if (pickedTime != null && mounted) {
          final newDeadline = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );

          setState(() => _isLoading = true);
          try {
            await _firestoreService.reopenProduct(_tenantId!, product.id, newDeadline);
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('PO Berhasil dibuka kembali!'), backgroundColor: Colors.green),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Gagal: $e')),
              );
            }
          } finally {
            if (mounted) setState(() => _isLoading = false);
          }
        }
      }
    }
  }

  void _showJoinPODialog(ProductModel product) {
    int quantity = 1;
    final noteController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            left: 24.w,
            right: 24.w,
            top: 24.h,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24.h,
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
                  'Tulis Pesanan',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  'Masukkan jumlah dan catatan tambahan untuk pesanan Anda.',
                  style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                ),
                SizedBox(height: 24.h),
                
                // Quantity Selector
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Jumlah Pesanan',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () {
                              if (quantity > 1) {
                                setModalState(() => quantity--);
                              }
                            },
                            icon: Icon(Icons.remove_rounded, size: 20.sp, color: AppTheme.primaryColor),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w),
                            child: Text(
                              '$quantity',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => setModalState(() => quantity++),
                            icon: Icon(Icons.add_rounded, size: 20.sp, color: AppTheme.primaryColor),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 24.h),
                
                // Notes Input
                Text(
                  'Catatan (Opsional)',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                TextField(
                  controller: noteController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Contoh: Pedas, Tanpa Sayur, atau request lainnya...',
                    hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
                    filled: true,
                    fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[200]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: const BorderSide(color: AppTheme.primaryColor),
                    ),
                  ),
                  style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
                ),
                SizedBox(height: 32.h),
                
                // Submit Button
                Container(
                  width: double.infinity,
                  height: 56.h,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16.r),
                    gradient: const LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: () async {
                      if (quantity <= 0) return;
                      
                      final order = OrderListModel(
                        id: '', // Generated by service
                        productId: product.id,
                        buyerId: _currentUser!.id,
                        buyerName: _currentUser!.name,
                        buyerPhone: _currentUser!.phone ?? '-',
                        quantity: quantity,
                        notes: noteController.text.isNotEmpty ? noteController.text : null,
                        createdAt: DateTime.now(),
                      );
                      
                      await _firestoreService.createProductOrder(_tenantId!, product.id, order);
                      if (context.mounted) {
                        context.pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Berhasil masuk list!')),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                    ),
                    child: Text(
                      'Kirim Pesanan',
                      style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _copyRecapToClipboard(ProductModel product, List<OrderListModel> orders) {
    String text = '*REKAP PESANAN: ${product.name}*\n';
    text += '--------------------------------\n';
    int total = 0;
    for (var i = 0; i < orders.length; i++) {
      final o = orders[i];
      text += '${i + 1}. ${o.buyerName} - ${o.quantity} pcs';
      if (o.notes != null) text += ' (${o.notes})';
      text += '\n';
      total += o.quantity;
    }
    text += '--------------------------------\n';
    text += 'Total: $total Pcs\n\n';
    text += 'Yuk yg belum, klik link ini: https://microfintech-paguyuban.web.app/marketplace/detail/${product.id}';

    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rekap disalin ke Clipboard!')));
  }

  Future<void> _cancelOrderConfirmation(ProductModel product, OrderListModel order) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.remove_shopping_cart_rounded, color: Colors.orange, size: 40.sp),
              ),
              SizedBox(height: 24.h),
              Text(
                'Batalkan Pesanan?',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                'Apakah Anda yakin ingin membatalkan pesanan ${order.quantity} pcs ini?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: isDark ? Colors.white70 : Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 32.h),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => context.pop(false),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                      child: Text(
                        'Tidak',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white60 : Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => context.pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                      child: Text(
                        'Ya, Batalkan',
                        style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _firestoreService.deleteProductOrder(_tenantId!, product.id, order.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pesanan berhasil dibatalkan')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal membatalkan: $e')),
          );
        }
      }
    }
  }

  Future<void> _deleteConfirmation(ProductModel product) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 40.sp),
              ),
              SizedBox(height: 24.h),
              Text(
                'Hapus Postingan?',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                'Postingan "${product.name}" akan dihapus permanen beserta data pemesannya. Tindakan ini tidak dapat dibatalkan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: isDark ? Colors.white70 : Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 32.h),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => context.pop(false),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                      child: Text(
                        'Batal',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white60 : Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => context.pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                      child: Text(
                        'Ya, Hapus',
                        style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _firestoreService.deleteProduct(_tenantId!, product.id);
        if (mounted) {
          context.pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Iklan berhasil dihapus')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menghapus: $e')),
          );
        }
      }
    }
  }
}
