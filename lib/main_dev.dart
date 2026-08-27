import 'package:microfintech/app_config.dart';
import 'package:microfintech/firebase_options_dev.dart';
import 'package:microfintech/main.dart';

void main() {
  mainCommon(AppConfig(
    appName: 'SiGuyub [DEV]',
    environment: Environment.dev,
    firebaseOptions: DefaultFirebaseOptionsDev.currentPlatform,
  ));
}
