import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/presentation/widgets/update_dialog.dart';

class VersionService {
  static final VersionService _instance = VersionService._internal();
  factory VersionService() => _instance;
  VersionService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  String? _minVersion;
  String? _latestVersion;
  String? _updateUrl;
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    try {
      final doc = await _firestore.collection('app_config').doc('version_config').get();
      if (doc.exists) {
        final data = doc.data()!;
        _minVersion = data['min_version'] as String?;
        _latestVersion = data['latest_version'] as String?;
        _updateUrl = data['update_url'] as String?;
      }
      _isInitialized = true;
    } catch (e) {
      debugPrint('Error initializing VersionService: $e');
    }
  }

  Future<UpdateStatus> checkUpdateStatus() async {
    if (!_isInitialized) await initialize();
    
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = '${packageInfo.version}+${packageInfo.buildNumber}';
      
      if (_minVersion != null && _isVersionLower(currentVersion, _minVersion!)) {
        return UpdateStatus(type: UpdateType.force, url: _updateUrl ?? '');
      }
      
      if (_latestVersion != null && _isVersionLower(currentVersion, _latestVersion!)) {
        return UpdateStatus(type: UpdateType.optional, url: _updateUrl ?? '');
      }
    } catch (e) {
      debugPrint('Error checking update status: $e');
    }
    
    return UpdateStatus(type: UpdateType.none, url: '');
  }

  Future<void> checkVersion(BuildContext context) async {
    final status = await checkUpdateStatus();
    if (status.type == UpdateType.force) {
      if (context.mounted) {
        _showUpdateDialog(context, force: true, updateUrl: status.url);
      }
    } else if (status.type == UpdateType.optional) {
      if (context.mounted) {
        _showUpdateDialog(context, force: false, updateUrl: status.url);
      }
    }
  }

  bool _isVersionLower(String current, String target) {
    try {
      // Split version and build number: "1.0.3+6" -> ["1.0.3", "6"]
      List<String> currentPartsFull = current.split('+');
      List<String> targetPartsFull = target.split('+');

      // Compare main versions (x.y.z)
      List<int> currentVParts = currentPartsFull[0].split('.').where((s) => s.isNotEmpty).map(int.parse).toList();
      List<int> targetVParts = targetPartsFull[0].split('.').where((s) => s.isNotEmpty).map(int.parse).toList();

      int maxVLength = currentVParts.length > targetVParts.length ? currentVParts.length : targetVParts.length;
      for (int i = 0; i < maxVLength; i++) {
        int v1 = i < currentVParts.length ? currentVParts[i] : 0;
        int v2 = i < targetVParts.length ? targetVParts[i] : 0;
        if (v1 < v2) return true;
        if (v1 > v2) return false;
      }

      // If main versions are equal, compare build numbers
      int currentBuild = currentPartsFull.length > 1 ? int.tryParse(currentPartsFull[1]) ?? 0 : 0;
      int targetBuild = targetPartsFull.length > 1 ? int.tryParse(targetPartsFull[1]) ?? 0 : 0;

      return currentBuild < targetBuild;
    } catch (e) {
      debugPrint('Error comparing versions ($current vs $target): $e');
      return false;
    }
  }

  void _showUpdateDialog(BuildContext context, {required bool force, required String updateUrl}) {
    showDialog(
      context: context,
      barrierDismissible: !force,
      builder: (context) => UpdateDialog(
        force: force,
        updateUrl: updateUrl,
      ),
    );
  }
}

enum UpdateType { none, optional, force }

class UpdateStatus {
  final UpdateType type;
  final String url;
  UpdateStatus({required this.type, required this.url});
}

