import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Application configuration with environment variables.
///
/// API keys are loaded from .env file at runtime (for development)
/// or from --dart-define at build time (for production).
class AppConfig {
  AppConfig._();

  /// Initialize configuration - must be called before accessing config values
  static Future<void> initialize() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (e) {
      // .env file not found - will use dart-define values or defaults
      // This is expected in production builds
    }
  }

  /// Gemini API key for AI features
  static String get geminiApiKey {
    // First try .env file, then dart-define, then placeholder
    return dotenv.env['GOOGLE_GEMINI_KEY'] ??
        const String.fromEnvironment(
          'GEMINI_API_KEY',
          defaultValue: '',
        );
  }

  /// Opik API key for LLM observability
  static String get opikApiKey {
    return dotenv.env['COMET_OPIK_KEY'] ??
        const String.fromEnvironment(
          'OPIK_API_KEY',
          defaultValue: '',
        );
  }

  /// Opik workspace name
  static String get opikWorkspace {
    return dotenv.env['OPIK_WORKSPACE'] ??
        const String.fromEnvironment(
          'OPIK_WORKSPACE',
          defaultValue: 'langlearn-workspace',
        );
  }

  /// Opik project name
  static String get opikProject {
    return dotenv.env['OPIK_PROJECT'] ??
        const String.fromEnvironment(
          'OPIK_PROJECT',
          defaultValue: 'langlearn',
        );
  }

  /// Opik API base URL
  static const opikBaseUrl = 'https://www.comet.com/opik/api/v1';

  /// Whether we're in debug mode
  static const isDebug = bool.fromEnvironment(
    'DEBUG',
    defaultValue: true,
  );

  /// Check if API keys are configured
  static bool get hasValidGeminiKey => geminiApiKey.isNotEmpty;

  static bool get hasValidOpikKey => opikApiKey.isNotEmpty;
}
