import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// API configuration for LLM service
/// 
/// IMPORTANT: Store API keys securely:
/// - Uses flutter_secure_storage for secure key storage
/// - Keys are stored in platform-specific secure storage
/// - Android: Uses KeyStore
/// - iOS: Uses Keychain
class ApiConfig {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// Base URL for OpenAI-compatible API
  /// Default: OpenAI, but can be changed for other providers
  static const String defaultBaseUrl = 'https://api.openai.com/v1';
  
  /// API endpoint for chat completions
  static const String chatEndpoint = '/chat/completions';
  
  /// Model to use (can be overridden)
  static const String defaultModel = 'gpt-4o-mini';
  
  /// Storage key for API key
  static const String _apiKeyStorageKey = 'openai_api_key';
  
  /// Storage key for base URL (optional override)
  static const String _baseUrlStorageKey = 'llm_base_url';
  
  /// Storage key for model (optional override)
  static const String _modelStorageKey = 'llm_model';
  
  /// Get API key from secure storage
  /// 
  /// Returns the API key from secure storage, or throws if not found
  static Future<String> getApiKey() async {
    final apiKey = await _storage.read(key: _apiKeyStorageKey);
    if (apiKey == null || apiKey.isEmpty) {
      throw StateError(
        'API key not found in secure storage. '
        'Please set it using ApiConfig.setApiKey() or through the app settings.',
      );
    }
    return apiKey;
  }
  
  /// Set API key in secure storage
  /// 
  /// Call this once to store your API key securely
  static Future<void> setApiKey(String apiKey) async {
    if (apiKey.isEmpty) {
      throw ArgumentError('API key cannot be empty');
    }
    await _storage.write(key: _apiKeyStorageKey, value: apiKey);
  }
  
  /// Check if API key is set
  static Future<bool> hasApiKey() async {
    final apiKey = await _storage.read(key: _apiKeyStorageKey);
    return apiKey != null && apiKey.isNotEmpty;
  }
  
  /// Delete API key from secure storage
  static Future<void> deleteApiKey() async {
    await _storage.delete(key: _apiKeyStorageKey);
  }
  
  /// Get base URL (checks secure storage first, then defaults)
  static Future<String> getBaseUrl() async {
    final storedUrl = await _storage.read(key: _baseUrlStorageKey);
    return storedUrl ?? defaultBaseUrl;
  }
  
  /// Set base URL override
  static Future<void> setBaseUrl(String baseUrl) async {
    await _storage.write(key: _baseUrlStorageKey, value: baseUrl);
  }
  
  /// Get model name (checks secure storage first, then defaults)
  static Future<String> getModel() async {
    final storedModel = await _storage.read(key: _modelStorageKey);
    return storedModel ?? defaultModel;
  }
  
  /// Set model override
  static Future<void> setModel(String model) async {
    await _storage.write(key: _modelStorageKey, value: model);
  }
}
