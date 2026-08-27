import 'package:flutter/material.dart';
import 'package:microfintech/services/version_service.dart';
import 'package:microfintech/presentation/widgets/update_dialog.dart';

class VersionGuard extends StatefulWidget {
  final Widget child;

  const VersionGuard({super.key, required this.child});

  @override
  State<VersionGuard> createState() => _VersionGuardState();
}

class _VersionGuardState extends State<VersionGuard> {
  UpdateStatus? _updateStatus;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkVersion();
  }

  Future<void> _checkVersion() async {
    final status = await VersionService().checkUpdateStatus();
    if (mounted) {
      setState(() {
        _updateStatus = status;
        _isChecking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      // Show nothing or the child while checking (to prevent extra flicker)
      // Since check is usually fast and children have their own loaders
      return widget.child;
    }

    if (_updateStatus?.type == UpdateType.force) {
      // Block the app ENTIRELY and show a dedicated screen
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: Theme.of(context),
        home: Scaffold(
          body: Center(
            child: UpdateDialog(
              force: true,
              updateUrl: _updateStatus!.url,
            ),
          ),
        ),
      );
    }

    // For optional or none, just show the app
    // The optional dialog will be handled by MainShell or can be triggered here if we have a Navigator
    return widget.child;
  }
}
