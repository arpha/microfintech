import 'package:microfintech/app_config.dart';
import 'package:microfintech/firebase_options_prod.dart';
import 'package:microfintech/main.dart';

void main() {
  mainCommon(AppConfig(
    appName: 'Guyub',
    environment: Environment.prod,
    firebaseOptions: DefaultFirebaseOptionsProd.currentPlatform,
  ));
}
