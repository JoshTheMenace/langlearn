/// Application configuration with environment variables.
///
/// API keys are loaded from environment variables at build time.
/// Use: flutter run --dart-define=GEMINI_API_KEY=xxx
class AppConfig {
  AppConfig._();

  /// Gemini API key for AI features
  static const geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: 'PLACEHOLDER_GEMINI_KEY',
  );

  /// Opik API key for LLM observability
  static const opikApiKey = String.fromEnvironment(
    'OPIK_API_KEY',
    defaultValue: 'PLACEHOLDER_OPIK_KEY',
  );

  /// Opik workspace name
  static const opikWorkspace = String.fromEnvironment(
    'OPIK_WORKSPACE',
    defaultValue: 'langlearn-workspace',
  );

  /// Opik project name
  static const opikProject = String.fromEnvironment(
    'OPIK_PROJECT',
    defaultValue: 'langlearn',
  );

  /// Opik API base URL
  static const opikBaseUrl = 'https://www.comet.com/opik/api/v1';

  /// Whether we're in debug mode
  static const isDebug = bool.fromEnvironment(
    'DEBUG',
    defaultValue: true,
  );

  /// Check if API keys are configured (not placeholders)
  static bool get hasValidGeminiKey =>
      geminiApiKey != 'PLACEHOLDER_GEMINI_KEY' && geminiApiKey.isNotEmpty;

  static bool get hasValidOpikKey =>
      opikApiKey != 'PLACEHOLDER_OPIK_KEY' && opikApiKey.isNotEmpty;
}
