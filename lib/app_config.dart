import 'package:firebase_core/firebase_core.dart';

enum Environment { dev, prod }

class AppConfig {
  static AppConfig? _instance;
  static AppConfig get instance => _instance!;

  final String appName;
  final Environment environment;
  final FirebaseOptions firebaseOptions;

  AppConfig({
    required this.appName,
    required this.environment,
    required this.firebaseOptions,
  }) {
    _instance = this;
  }

  bool get isDev => environment == Environment.dev;
  bool get isProd => environment == Environment.prod;
}
