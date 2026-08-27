import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/data/models/user_model.dart';

class UserService extends ChangeNotifier {
  static final UserService _instance = UserService._internal();
  static UserService get instance => _instance;

  UserService._internal() {
    // Listen to Tenant Changes to switch user stream automatically
    TenantService.instance.addListener(_onTenantChanged);
  }

  final _firestoreService = FirestoreService();
  StreamSubscription<UserModel?>? _userSubscription;
  UserModel? _currentUser;
  bool _isLoading = true;
  String? _lastTenantId;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isKetua => _currentUser?.isKetua ?? false;
  bool _isPremiumGlobal = false;
  bool get isPremiumGlobal => _isPremiumGlobal;
  bool get isPremiumActive => _isPremiumGlobal || (_currentUser?.isPremiumActive ?? false);

  void _onTenantChanged() {
    final newTenantId = TenantService.instance.currentTenantId;
    if (newTenantId != _lastTenantId) {
      _lastTenantId = newTenantId;
      _initUserStream();
    }
  }

  Future<void> initialize() async {
    _lastTenantId = TenantService.instance.currentTenantId;
    await _initUserStream();
  }
  
  Future<void> _initUserStream() async {
    _isLoading = true;
    notifyListeners();

    final uid = FirebaseAuth.instance.currentUser?.uid;
    final tenantId = TenantService.instance.currentTenantId;

    _userSubscription?.cancel();

    if (uid != null && tenantId != null) {
      _userSubscription = _firestoreService.getUserStream(tenantId, uid).listen((user) {
        // Only notify if relevant user data changed (ignore FCM token/timestamp updates)
        final bool shouldNotify = _currentUser?.id != user?.id ||
            _currentUser?.role != user?.role ||
            _currentUser?.name != user?.name ||
            _currentUser?.status != user?.status ||
            _currentUser?.isActive != user?.isActive ||
            _currentUser?.linkedMemberId != user?.linkedMemberId ||
            _currentUser?.isPremium != user?.isPremium ||
            _currentUser?.premiumEndDate != user?.premiumEndDate ||
            _isLoading; // Always notify on first load
        
        _currentUser = user;
        _isLoading = false;

        // Check global premium whenever user data is loaded
        if (uid != null) {
          _firestoreService.getUserGlobalPremiumStatus(uid).then((isGlobal) {
            if (isGlobal != _isPremiumGlobal) {
              _isPremiumGlobal = isGlobal;
              notifyListeners();
            }
          });
        }
        
        if (shouldNotify) {
          notifyListeners();
          // Debug - only log when actually notifying
          if (user != null) {
            print('UserService: Updated Role ${user.role} for Tenant $tenantId');
          }
        }
      });
    } else {
      _currentUser = null;
      _isLoading = false;
      notifyListeners();
    }
  }

  // Refresh manually if needed (rarely used due to stream)
  Future<void> refresh() async {
    await _initUserStream();
  }
  
  // Clear user state on logout
  void clear() {
    _userSubscription?.cancel();
    _userSubscription = null;
    _currentUser = null;
    _isLoading = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _userSubscription?.cancel();
    TenantService.instance.removeListener(_onTenantChanged);
    super.dispose();
  }
}
