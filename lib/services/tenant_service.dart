import 'package:flutter/foundation.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TenantService extends ChangeNotifier {
  static final TenantService _instance = TenantService._internal();
  static TenantService get instance => _instance;

  TenantService._internal();

  static const String _tenantIdKey = 'selected_tenant_id';
  String? _currentTenantId;
  TenantModel? _currentTenant;

  String? get currentTenantId => _currentTenantId;
  TenantModel? get currentTenant => _currentTenant;
  bool get isPremiumActive => _currentTenant?.isPremiumActive ?? false;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentTenantId = prefs.getString(_tenantIdKey);
      if (_currentTenantId != null) {
        _currentTenant = await FirestoreService().getTenant(_currentTenantId!);
      }
    } catch (e) {
      debugPrint('Error initializing TenantService: $e');
    }
    notifyListeners();
  }

  Future<void> switchTenant(String tenantId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tenantIdKey, tenantId);
    _currentTenantId = tenantId;
    _currentTenant = await FirestoreService().getTenant(tenantId);
    notifyListeners();
  }

  Future<void> updateCurrentTenant(TenantModel tenant) async {
    if (_currentTenantId == tenant.id) {
      _currentTenant = tenant;
      notifyListeners();
    }
  }

  Future<void> clearTenant() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tenantIdKey);
    _currentTenantId = null;
    _currentTenant = null;
    notifyListeners();
  }
}

