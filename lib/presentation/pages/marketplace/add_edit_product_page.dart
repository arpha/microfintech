import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:ui';
import 'package:intl/intl.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/storage_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/ad_service.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'dart:io' as io;

class AddEditProductPage extends StatefulWidget {
  final ProductModel? product;
  const AddEditProductPage({super.key, this.product});

  @override
  State<AddEditProductPage> createState() => _AddEditProductPageState();
}

class _AddEditProductPageState extends State<AddEditProductPage> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  final _storageService = StorageService();
  final _picker = ImagePicker();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _barterRequirementsController = TextEditingController();
  final _locationInfoController = TextEditingController();
  final _minOrderController = TextEditingController(); // New
  final _estimatedDeliveryController = TextEditingController(); // New
  
  DateTime? _selectedDeadline; // New for PO

  // Default to sell (PO)
  final MarketplaceTransactionType _transactionType = MarketplaceTransactionType.sell;
  String _category = 'Umum';
  
  // Images already on server (URLs)
  final List<String> _existingImageUrls = [];
  // New images selected from gallery (Local files)
  final List<XFile> _newImages = [];
  
  bool _isLoading = false;

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;

  bool get _isEdit => widget.product != null;

  final List<String> _categories = [
    'Umum', 'Makanan', 'Sembako', 'Elektronik', 'Pakaian', 'Hobi', 'Jasa', 'Lainnya'
  ];

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      final p = widget.product!;
      _nameController.text = p.name;
      _descriptionController.text = p.description;
      _priceController.text = p.price.toInt().toString();
      _barterRequirementsController.text = p.barterRequirements ?? '';
      _locationInfoController.text = p.locationInfo ?? '';
      _category = p.category;
      _existingImageUrls.addAll(p.imageUrls);
      _selectedDeadline = p.poDeadline;
      if (p.minOrder != null) _minOrderController.text = p.minOrder.toString();
      _estimatedDeliveryController.text = p.estimatedDelivery ?? '';
    }
    _retrieveLostData();
  }

  Future<void> _retrieveLostData() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) return;
    if (response.files != null) {
      if (mounted) {
        setState(() {
          _newImages.addAll(response.files!);
        });
      }
    } else if (response.file != null) {
      if (mounted) {
        setState(() {
          _newImages.add(response.file!);
        });
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _barterRequirementsController.dispose();
    _locationInfoController.dispose();
    _minOrderController.dispose();
    _estimatedDeliveryController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final totalImages = _existingImageUrls.length + _newImages.length;
    if (totalImages >= 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maksimal 3 foto')),
      );
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: EdgeInsets.fromLTRB(24.w, 12.h, 24.w, MediaQuery.of(context).padding.bottom + 32.h),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30.r)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40.w,
              height: 4.h,
              margin: EdgeInsets.only(bottom: 24.h),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.3),
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            Center(
              child: Text(
                'Tambah Foto Produk',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ),
            SizedBox(height: 24.h),
            Row(
              children: [
                Expanded(
                  child: _buildPickerCard(
                    icon: Icons.camera_alt_rounded,
                    label: 'Kamera',
                    color: Colors.blue,
                    isDark: isDark,
                    onTap: () {
                      context.pop();
                      _pickFromCamera();
                    },
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: _buildPickerCard(
                    icon: Icons.photo_library_rounded,
                    label: 'Galeri',
                    color: Colors.purple,
                    isDark: isDark,
                    onTap: () {
                      context.pop();
                      _pickFromGallery();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickerCard({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24.r),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 24.h),
        decoration: BoxDecoration(
          color: isDark ? color.withOpacity(0.05) : color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(24.r),
          border: Border.all(color: color.withOpacity(0.1)),
        ),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 32.sp),
            ),
            SizedBox(height: 12.h),
            Text(
              label,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFromCamera() async {
    final totalImages = _existingImageUrls.length + _newImages.length;
    final XFile? image = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    
    if (image != null) {
      setState(() {
        _newImages.add(image);
      });
    }
  }

  Future<void> _pickFromGallery() async {
    final totalImages = _existingImageUrls.length + _newImages.length;
    final List<XFile> selectedImages = await _picker.pickMultiImage(
      imageQuality: 70,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    
    if (selectedImages.isNotEmpty) {
      setState(() {
        final remainingSlots = 3 - totalImages;
        _newImages.addAll(selectedImages.take(remainingSlots));
      });
    }
  }

  void _removeExistingImage(int index) {
    setState(() {
      _existingImageUrls.removeAt(index);
    });
  }

  void _removeNewImage(int index) {
    setState(() {
      _newImages.removeAt(index);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_existingImageUrls.isEmpty && _newImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambahkan minimal 1 foto produk')),
      );
      return;
    }

    // Validate Deadline for PO (Always required now)
    if (_selectedDeadline == null) {
       ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tentukan batas waktu (Deadline) PO')),
      );
      return;
    }
    
    if (_tenantId == null || _currentUser == null) return;

    setState(() => _isLoading = true);

    try {
      // 1. Upload New Images
      List<String> finalImageUrls = List.from(_existingImageUrls);
      
      for (var i = 0; i < _newImages.length; i++) {
        final destination = 'tenants/$_tenantId/public/marketplace/${_currentUser!.id}/${DateTime.now().millisecondsSinceEpoch}_new_$i.jpg';
        final url = await _storageService.uploadFile(
          destination: destination,
          xFile: _newImages[i],
          metadata: {'uploaderId': _currentUser!.id},
        );
        finalImageUrls.add(url);
      }

      // 2. Prepare Product Model
      final product = ProductModel(
        id: _isEdit ? widget.product!.id : '',
        tenantId: _tenantId!,
        sellerId: _currentUser!.id,
        sellerName: _currentUser!.name,
        sellerPhone: _currentUser!.phone ?? '',
        sellerPhotoUrl: _currentUser!.photoUrl,
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        price: double.tryParse(_priceController.text.replaceAll('.', '')) ?? 0,
        imageUrls: finalImageUrls,
        category: _category,
        transactionType: _transactionType,
        barterRequirements: null,
        locationInfo: null,
        createdAt: _isEdit ? widget.product!.createdAt : DateTime.now(),
        isActive: _isEdit ? widget.product!.isActive : true,
        viewCount: _isEdit ? widget.product!.viewCount : 0,
        isVerified: _isEdit ? widget.product!.isVerified : false,
        poDeadline: _selectedDeadline,
        minOrder: int.tryParse(_minOrderController.text.replaceAll('.', '')),
        estimatedDelivery: _estimatedDeliveryController.text.trim(),
        status: ProductStatus.open,
        isArchived: _isEdit ? widget.product!.isArchived : false,
        wasPostedAsPremium: _isEdit ? widget.product!.wasPostedAsPremium : _currentUser!.isPremiumActive,
      );

      // 3. Save to Firestore
      if (_isEdit) {
        await _firestoreService.updateProduct(_tenantId!, product);
      } else {
        await _firestoreService.createProduct(_tenantId!, product);
      }

      if (!_isEdit) {
        await AdService.instance.showInterstitialAd();
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEdit ? 'Iklan berhasil diperbarui' : 'Berhasil memposting iklan'), 
            backgroundColor: Colors.green
          ),
        );
        context.pop(true); // Return true to indicate success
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit PO' : 'Buka PO Baru'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? Colors.white : Colors.black87,
        centerTitle: true,
      ),
      body: _isLoading 
        ? Center(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(color: AppTheme.primaryColor),
              SizedBox(height: 16.h),
              Text('Sedang memproses...', style: TextStyle(color: isDark ? Colors.white : Colors.black87)),
            ],
          ))
        : Stack(
            children: [
              // 1. Base Background
              Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                ),
              ),

              // 2. Mesh Blurs (Same as Info Page)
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

              // 3. Content
              SafeArea(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 40.h),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      // Form Header Card
                      _buildFormCard(
                        isDark: isDark,
                        children: [
                          _buildImagePicker(isDark),
                        ],
                      ),
                      SizedBox(height: 20.h),

                      _buildFormCard(
                        isDark: isDark,
                        children: [
                          _buildHeader('Informasi Produk'),
                          SizedBox(height: 16.h),
                          // Name
                          _buildTextField(
                            controller: _nameController,
                            label: 'Nama Barang/Jasa',
                            icon: Icons.shopping_bag_outlined,
                            isDark: isDark,
                            validator: (v) => v?.trim().isEmpty ?? true ? 'Nama produk wajib diisi' : null,
                          ),
                          SizedBox(height: 16.h),

                          // Category
                          _buildDropdownField(
                            isDark: isDark,
                            value: _category,
                            label: 'Kategori',
                            icon: Icons.category_outlined,
                            items: _categories,
                            onChanged: (v) => setState(() => _category = v!),
                          ),
                        ],
                      ),
                      SizedBox(height: 20.h),

                      _buildFormCard(
                        isDark: isDark,
                        children: [
                          _buildHeader('Detail Pesanan (PO)'),
                          SizedBox(height: 16.h),
                          
                          // PO Deadline
                          _buildDatePickerField(
                            isDark: isDark,
                            label: 'Batas Waktu Pesanan (Close PO) *',
                            icon: Icons.timer_outlined,
                            value: _selectedDeadline != null 
                              ? DateFormat('EEEE, dd MMM yyyy • HH:mm', 'id_ID').format(_selectedDeadline!)
                              : 'Pilih Tanggal & Jam Tertutup',
                            onTap: _pickDeadline,
                          ),
                          SizedBox(height: 16.h),

                          // Min Order
                          _buildTextField(
                            controller: _minOrderController,
                            label: 'Target Minimal Order (Opsional)',
                            icon: Icons.analytics_outlined,
                            suffixText: 'Pcs/Porsi',
                            isDark: isDark,
                            keyboardType: TextInputType.number,
                            hint: 'Contoh: 10',
                          ),
                          SizedBox(height: 16.h),

                          // Price
                          _buildTextField(
                            controller: _priceController,
                            label: 'Harga Satuan (Rp) *',
                            icon: Icons.payments_outlined,
                            prefixText: 'Rp ',
                            isDark: isDark,
                            keyboardType: TextInputType.number,
                            validator: (v) => v?.trim().isEmpty ?? true ? 'Harga wajib diisi' : null,
                          ),
                          SizedBox(height: 16.h),

                          // Estimated Delivery
                          _buildTextField(
                            controller: _estimatedDeliveryController,
                            label: 'Estimasi Pengiriman/Selesai *',
                            icon: Icons.local_shipping_outlined,
                            isDark: isDark,
                            hint: 'Contoh: H+3 setelah tutup PO',
                            validator: (v) => v?.trim().isEmpty ?? true ? 'Estimasi pengiriman wajib diisi' : null,
                          ),
                        ],
                      ),
                      SizedBox(height: 20.h),

                      _buildFormCard(
                        isDark: isDark,
                        children: [
                          _buildHeader('Deskripsi'),
                          SizedBox(height: 16.h),
                          // Description
                          _buildTextField(
                            controller: _descriptionController,
                            label: 'Deskripsi Produk/Jasa *',
                            icon: Icons.description_outlined,
                            isDark: isDark,
                            maxLines: 5,
                            validator: (v) => v?.trim().isEmpty ?? true ? 'Deskripsi wajib diisi' : null,
                          ),
                        ],
                      ),

                      SizedBox(height: 32.h),

                      // Submit Button
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16.r),
                          gradient: const LinearGradient(
                            colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryColor.withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: EdgeInsets.symmetric(vertical: 18.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          ),
                          child: Text(
                            _isEdit ? 'Simpan Perubahan' : 'Posting Sekarang',
                            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                          ),
                        ),
                      ),
                      SizedBox(height: 20.h),
                    ],
                  ),
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildFormCard({required List<Widget> children, required bool isDark}) {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.1) : Colors.white),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    String? prefixText,
    String? suffixText,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefixText,
        suffixText: suffixText,
        prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 22.sp),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide.none),
        filled: true,
        fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
        labelStyle: TextStyle(color: Colors.grey[600], fontSize: 13.sp),
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      ),
      validator: validator,
    );
  }

  Widget _buildDropdownField({
    required String value,
    required String label,
    required IconData icon,
    required List<String> items,
    required void Function(String?) onChanged,
    required bool isDark,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      items: items.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
      onChanged: onChanged,
      dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 22.sp),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide.none),
        filled: true,
        fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
        labelStyle: TextStyle(color: Colors.grey[600], fontSize: 13.sp),
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      ),
    );
  }

  Widget _buildDatePickerField({
    required String label,
    required IconData icon,
    required String value,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 22.sp),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r), borderSide: BorderSide.none),
          filled: true,
          fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
          labelStyle: TextStyle(color: Colors.grey[600], fontSize: 13.sp),
          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        ),
        child: Text(
          value,
          style: TextStyle(
            fontSize: 14.sp,
            color: value.contains('Pilih') ? Colors.grey : (isDark ? Colors.white : Colors.black87),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDeadline ?? DateTime.now().add(const Duration(days: 3)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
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
      if (!mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDeadline ?? DateTime.now()),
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
      
      if (time != null) {
        setState(() {
          _selectedDeadline = DateTime(
            picked.year, picked.month, picked.day,
            time.hour, time.minute
          );
        });
      }
    }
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

  Widget _buildHeader(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.bold,
        color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87,
        letterSpacing: -0.5,
      ),
    );
  }

  Widget _buildImagePicker(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader('Foto Produk/Layanan (Maks 3) *'),
        SizedBox(height: 16.h),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              // Show Existing Images (from URLs)
              ..._existingImageUrls.asMap().entries.map((entry) {
                return Padding(
                  padding: EdgeInsets.only(right: 12.w),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CustomNetworkImage(
                        imageUrl: entry.value,
                        width: 90.w,
                        height: 90.w,
                        borderRadius: 16.r,
                      ),
                      Positioned(
                        top: -8,
                        right: -8,
                        child: GestureDetector(
                          onTap: () => _removeExistingImage(entry.key),
                          child: Container(
                            padding: EdgeInsets.all(4.w),
                            decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                            child: Icon(Icons.close, color: Colors.white, size: 14.sp),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              
              // Show New Images (from file)
              ..._newImages.asMap().entries.map((entry) {
                return Padding(
                  padding: EdgeInsets.only(right: 12.w),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 90.w,
                        height: 90.w,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
                          image: DecorationImage(
                            image: kIsWeb 
                                ? NetworkImage(entry.value.path) as ImageProvider
                                : FileImage(io.File(entry.value.path)),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Positioned(
                        top: -8,
                        right: -8,
                        child: GestureDetector(
                          onTap: () => _removeNewImage(entry.key),
                          child: Container(
                            padding: EdgeInsets.all(4.w),
                            decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle),
                            child: Icon(Icons.close, color: Colors.white, size: 14.sp),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              
              if (_existingImageUrls.length + _newImages.length < 3)
                InkWell(
                  onTap: _pickImages,
                  borderRadius: BorderRadius.circular(16.r),
                  child: Container(
                    width: 90.w,
                    height: 90.w,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey[300]!,
                        style: BorderStyle.solid,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_outlined, color: AppTheme.primaryColor, size: 28.sp),
                        SizedBox(height: 4.h),
                        Text('Foto', style: TextStyle(fontSize: 11.sp, color: Colors.grey[600])),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
