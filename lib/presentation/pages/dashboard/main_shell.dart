import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';
import 'package:go_router/go_router.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_input_dialog.dart';
import 'package:microfintech/services/version_service.dart';

class MainShell extends StatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _firestoreService = FirestoreService();
  String? _lastLoadedTenantId;
  int _currentIndex = 0;
  UserModel? _currentUser;
  RoleService? _roleService;
  bool _isLoading = true;
  bool _fcmInitialized = false; // Guard to prevent infinite loop

  @override
  void initState() {
    super.initState();
    // Listen to User Service (which handles tenant & stream automatically)
    UserService.instance.addListener(_onUserChanged);
    _checkLostCameraData();

    // Check for optional updates (Force updates are handled by VersionGuard at root)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      VersionService().checkVersion(context);
    });
  }

  Future<void> _checkLostCameraData() async {
    final ImagePicker picker = ImagePicker();
    final LostDataResponse response = await picker.retrieveLostData();
    
    if (response.isEmpty) return;
    
    if (response.file != null) {
      // Wait for app to be ready
      await Future.delayed(const Duration(seconds: 1));
      
      if (mounted) {
        // Wait until we have tenant and user info from service
        int retry = 0;
        while ((TenantService.instance.currentTenantId == null || UserService.instance.currentUser == null) && retry < 20) {
          await Future.delayed(const Duration(milliseconds: 500));
          retry++;
        }

        final tenantId = TenantService.instance.currentTenantId;
        final user = UserService.instance.currentUser;

        if (tenantId != null && user != null && mounted) {
          showDialog(
            context: context,
            builder: (context) => TransactionInputDialog(
              tenantId: tenantId,
              userId: user.id,
              recoveryFile: response.file,
            ),
          );
        }
      }
    }
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Update state when dependencies change (safe to access context here)
    _onUserChanged();
  }

  @override
  void dispose() {
    UserService.instance.removeListener(_onUserChanged);
    super.dispose();
  }

  void _onUserChanged() {
    if (!mounted) return;
    
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final tenantId = TenantService.instance.currentTenantId;
    final newUser = UserService.instance.currentUser;
    final newIsLoading = UserService.instance.isLoading;
    
    // SECURITY: If user was logged in but is now null (deleted/removed), redirect
    if (!newIsLoading && newUser == null && _currentUser != null && tenantId != null) {
      // User was removed from tenant - redirect to tenant selection
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Anda telah dihapus dari paguyuban ini.'),
              backgroundColor: Colors.red,
            ),
          );
          context.go('/tenant-selection');
        }
      });
      return;
    }
    
    // Only call setState if data actually changed
    final userChanged = _currentUser?.id != newUser?.id || 
                        _currentUser?.role != newUser?.role ||
                        _currentUser?.name != newUser?.name;
    final loadingChanged = _isLoading != newIsLoading;
    final tenantChanged = _lastLoadedTenantId != tenantId;
    
    if (userChanged || loadingChanged || tenantChanged) {
      setState(() {
        _currentUser = newUser;
        if (_currentUser != null) {
          _roleService = RoleService(_currentUser!);
        }
        _isLoading = newIsLoading;
        _lastLoadedTenantId = tenantId;
      });
      _updateIndex();
    }
    
    // Initialize FCM only ONCE (prevent infinite loop from token save triggering stream update)
    if (!_fcmInitialized && uid != null && tenantId != null && _currentUser != null) {
      _fcmInitialized = true;
      _initFCM(tenantId, uid);
    }
  }

  // NOTE: Loading logical moved to UserService
  Future<void> _loadCurrentUser() async {
    // Legacy: Trigger manual refresh if needed, but stream should handle it
    await UserService.instance.refresh();
  }

  Future<void> _initFCM(String tenantId, String uid) async {
    final messaging = FirebaseMessaging.instance;
    
    // Request permission
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // Get token
      final token = await messaging.getToken();
      if (token != null) {
        // Save FCM token to ALL user's tenants (for multi-tenant notification support)
        await _firestoreService.saveDeviceTokenToAllTenants(uid, token);
        print('FCM Token saved to all tenants for user $uid');
      }
      
      // Listen for token refreshes
      messaging.onTokenRefresh.listen((newToken) {
        _firestoreService.saveDeviceTokenToAllTenants(uid, newToken);
      });
    }
  }

  List<_NavItem> get _navItems {
    final items = <_NavItem>[
      _NavItem(
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard_rounded,
        label: 'Beranda',
        path: '/dashboard',
      ),
    ];

    // Only show Anggota tab for admin
    if (_roleService?.showMembersTab ?? false) {
      items.add(_NavItem(
        icon: Icons.people_outline,
        activeIcon: Icons.people_rounded,
        label: 'Anggota',
        path: '/members',
      ));
    }

    items.addAll([
      _NavItem(
        icon: Icons.qr_code_scanner_outlined,
        activeIcon: Icons.qr_code_scanner_rounded,
        label: 'QR Code',
        path: '/qr-code',
      ),
      _NavItem(
        icon: Icons.newspaper_outlined,
        activeIcon: Icons.newspaper_rounded,
        label: 'Momen',
        path: '/feed',
      ),
      _NavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person_rounded,
        label: 'Profil',
        path: '/profile',
      ),
    ]);

    return items;
  }



  void _updateIndex() {
    final location = GoRouterState.of(context).uri.path;
    final items = _navItems;
    
    debugPrint('MainShell Current Location: $location');

    // Special handling for features that should map to Beranda (index 0)
    if (location.startsWith('/finance/dashboard') || 
        location.startsWith('/emergency-alert') ||
        location.startsWith('/polls') ||
        location.startsWith('/events') ||
        location.startsWith('/marketplace')) {
      if (_currentIndex != 0) {
        setState(() => _currentIndex = 0);
      }
      return;
    }

    for (int i = 0; i < items.length; i++) {
      if (location.startsWith(items[i].path)) {
        if (_currentIndex != i) {
          setState(() => _currentIndex = i);
        }
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final items = _navItems;
    
    // Ensure current index is valid
    if (_currentIndex >= items.length) {
      _currentIndex = 0;
    }

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 20,
              offset: const Offset(0, -8),
            ),
          ],
          border: Border.all(
            color: Colors.grey.withOpacity(0.05),
            width: 1,
          ),
        ),
        child: SafeArea(
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 4.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: items.asMap().entries.map((entry) {
                final index = entry.key;
                final item = entry.value;
                final isSelected = _currentIndex == index;

                final navIcon = Icon(
                  isSelected ? item.activeIcon : item.icon,
                  color: isSelected ? AppTheme.primaryColor : Colors.grey[400],
                  size: 24.sp,
                );

                return Flexible(
                  flex: isSelected ? 16 : 10,
                  fit: FlexFit.tight,
                  child: InkWell(
                    onTap: () {
                      setState(() => _currentIndex = index);
                      context.go(item.path);
                    },
                    borderRadius: BorderRadius.circular(20.r),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      padding: EdgeInsets.symmetric(
                        horizontal: isSelected ? 4.w : 2.w,
                        vertical: 6.h,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected 
                            ? AppTheme.primaryColor.withOpacity(0.1) 
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (item.label == 'Profil' && _lastLoadedTenantId != null && (_roleService?.isAdmin ?? false))
                            StreamBuilder<List<UserModel>>(
                              stream: _firestoreService.getPendingUsersStream(_lastLoadedTenantId!),
                              builder: (context, userSnapshot) {
                                return StreamBuilder<List<dynamic>>(
                                  stream: _firestoreService.getPendingPaymentsStream(_lastLoadedTenantId!),
                                  builder: (context, paymentSnapshot) {
                                    final pendingUsers = userSnapshot.hasData ? userSnapshot.data!.length : 0;
                                    final pendingPayments = paymentSnapshot.hasData ? paymentSnapshot.data!.length : 0;
  
                                    int count = 0;
                                    if (_roleService?.isSuperAdmin ?? false) {
                                      count = pendingUsers + pendingPayments;
                                    } else if (_roleService?.isKetua ?? false) {
                                      count = pendingUsers;
                                    } else if (_roleService?.isBendahara ?? false) {
                                      count = pendingPayments;
                                    }
  
                                    return Badge(
                                      label: Text(count.toString(), style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold)),
                                      isLabelVisible: count > 0,
                                      backgroundColor: Colors.red,
                                      largeSize: 20.sp,
                                      offset: Offset(4.w, -4.w),
                                      child: navIcon,
                                    );
                                  },
                                );
                              },
                            )
                          else
                            navIcon,
                          if (isSelected) ...[
                            SizedBox(width: 4.w),
                            Flexible(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  color: AppTheme.primaryColor,
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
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
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String path;

  _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.path,
  });
}
