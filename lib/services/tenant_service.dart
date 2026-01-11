import 'package:shared_preferences/shared_preferences.dart';

class TenantService {
  static const String _tenantIdKey = 'current_tenant_id';
  
  // Get current tenant ID
  static Future<String?> getCurrentTenantId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tenantIdKey);
  }

  // Set current tenant ID
  static Future<void> setCurrentTenantId(String tenantId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tenantIdKey, tenantId);
  }

  // Clear tenant ID (for logout)
  static Future<void> clearTenantId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tenantIdKey);
  }
}
