import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class MainShell extends StatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final _firestoreService = FirestoreService();
  int _currentIndex = 0;
  UserModel? _currentUser;
  RoleService? _roleService;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final tenantId = await _firestoreService.getUserTenantId(uid);
      if (tenantId != null) {
        final user = await _firestoreService.getCurrentUser(tenantId, uid);
        if (mounted) {
          setState(() {
            _currentUser = user;
            _roleService = RoleService(user);
            _isLoading = false;
          });
          
          // Init FCM after user is loaded
          _initFCM(tenantId, uid);
        }
      }
    }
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
        await _firestoreService.saveDeviceToken(tenantId, uid, token);
      }
      
      // Listen for token refreshes
      messaging.onTokenRefresh.listen((newToken) {
        _firestoreService.saveDeviceToken(tenantId, uid, newToken);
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
        icon: Icons.payments_outlined,
        activeIcon: Icons.payments_rounded,
        label: 'Iuran',
        path: '/contributions',
      ),
      _NavItem(
        icon: Icons.casino_outlined,
        activeIcon: Icons.casino_rounded,
        label: 'Arisan',
        path: '/arisan',
      ),
      _NavItem(
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        label: 'Transaksi',
        path: '/transactions',
      ),
    ]);

    return items;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateIndex();
  }

  void _updateIndex() {
    final location = GoRouterState.of(context).uri.path;
    final items = _navItems;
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          context.go(items[index].path);
        },
        destinations: items.map((item) {
          return NavigationDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.activeIcon),
            label: item.label,
          );
        }).toList(),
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
