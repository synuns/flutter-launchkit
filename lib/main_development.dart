import 'package:launchkit/app/bootstrap.dart';
import 'package:launchkit/app/config/app_config.dart';

AppConfig developmentAppConfig() => AppConfig.development();

Future<void> runDevelopmentApp({
  BootstrapFactories factories = const BootstrapFactories(),
  FlutterBindingInitializer? initializeBinding,
  FlutterAppRunner? appRunner,
}) {
  return runLaunchKit(
    config: developmentAppConfig(),
    factories: factories,
    initializeBinding: initializeBinding,
    appRunner: appRunner,
  );
}

Future<void> main() => runDevelopmentApp();
