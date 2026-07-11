enum AppEnvironment {
  development,
  production;

  bool get isDevelopment => switch (this) {
    AppEnvironment.development => true,
    AppEnvironment.production => false,
  };

  String get flavorName => switch (this) {
    AppEnvironment.development => 'development',
    AppEnvironment.production => 'production',
  };
}
