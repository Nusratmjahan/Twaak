// COPY this file to lib/core/secrets.dart and paste your key there.
// Do NOT commit secrets.dart to git.
class Secrets {
  // Split to make casual scraping a bit harder. Still NOT fully secure.
  static const List<String> _k = ["AI", "_", "KEY", "_", "HERE"];
  static String get geminiApiKey => _k.join().replaceAll("_", "");
}
