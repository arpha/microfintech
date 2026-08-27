import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/routes.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/services/accessibility_service.dart';
import 'package:microfintech/presentation/widgets/version_guard.dart';

import 'package:microfintech/app_config.dart';

class App extends StatelessWidget {
  final AppConfig config;
  const App({super.key, required this.config});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AccessibilityService.instance,
      builder: (context, child) {
        final scaleFactor = AccessibilityService.instance.textScaleFactor;
        
        return ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scaleFactor),
              ),
              child: VersionGuard(
                child: MaterialApp.router(
                  title: config.appName,
                  debugShowCheckedModeBanner: config.isDev,
                  theme: AppTheme.lightTheme,
                  darkTheme: AppTheme.darkTheme,
                  themeMode: ThemeMode.system,
                  routerConfig: appRouter,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
