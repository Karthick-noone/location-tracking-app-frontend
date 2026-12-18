class AppConfig {
  /// Default API address. 10.0.2.2 reaches your PC from the Android emulator.
  /// Override at build time:
  ///   flutter build apk --release --dart-define=API_URL=https://api.yourdomain.com
  /// Or change it at runtime from the gear icon on the login screen.
  static const String defaultBaseUrl =
      String.fromEnvironment('API_URL', defaultValue: 'https://trackerappbackend.seataxi.in');
      // String.fromEnvironment('API_URL', defaultValue: 'https://onespark.seataxi.in');
      // String.fromEnvironment('API_URL', defaultValue: 'http://192.168.1.197:3001');

  static const String userAgentPackage = 'com.mindtek.stafftracker';
}
