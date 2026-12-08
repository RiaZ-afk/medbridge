import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

/// Generic OpenAI-compatible LLM API client
/// 
/// This is designed to work with OpenAI and other compatible providers
/// (e.g., Anthropic Claude via proxy, local LLM servers, etc.)
class LlmApiClient {
  final String baseUrl;
  final String apiKey;
  final String model;
  final http.Client httpClient;

  LlmApiClient({
    String? baseUrl,
    String? apiKey,
    String? model,
    http.Client? httpClient,
  })  : baseUrl = baseUrl ?? '',
        apiKey = apiKey ?? '',
        model = model ?? '',
        httpClient = httpClient ?? http.Client();

  /// Create client with async configuration loading
  static Future<LlmApiClient> create({
    String? baseUrl,
    String? apiKey,
    String? model,
    http.Client? httpClient,
  }) async {
    return LlmApiClient(
      baseUrl: baseUrl ?? await ApiConfig.getBaseUrl(),
      apiKey: apiKey ?? await ApiConfig.getApiKey(),
      model: model ?? await ApiConfig.getModel(),
      httpClient: httpClient,
    );
  }

  /// Make a chat completion request
  /// 
  /// Returns the raw response text from the LLM
  Future<String> chatCompletion({
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.7,
    int maxTokens = 2000,
  }) async {
    final url = Uri.parse('$baseUrl${ApiConfig.chatEndpoint}');
    
    final requestBody = {
      'model': model,
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userPrompt},
      ],
      'temperature': temperature,
      'max_tokens': maxTokens,
      'response_format': {'type': 'json_object'}, // Request JSON response
    };

    try {
      final response = await httpClient.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode(requestBody),
      ).timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          throw TimeoutException('Request timed out after 60 seconds');
        },
      );

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;
        final choices = jsonResponse['choices'] as List<dynamic>?;
        if (choices != null && choices.isNotEmpty) {
          final message = choices[0]['message'] as Map<String, dynamic>?;
          final content = message?['content'] as String?;
          if (content != null) {
            return content;
          }
        }
        throw Exception('Invalid response format: no content found');
      } else if (response.statusCode == 401) {
        throw Exception('Authentication failed. Check your API key.');
      } else if (response.statusCode == 429) {
        // Parse rate limit error details if available
        try {
          final errorBody = jsonDecode(response.body) as Map<String, dynamic>?;
          final errorMessage = errorBody?['error']?['message'] as String?;
          if (errorMessage != null && errorMessage.contains('rate_limit_exceeded')) {
            throw RateLimitException(
              'You have exceeded the rate limit for API requests. '
              'Please wait a few minutes before trying again, or upgrade your OpenAI plan.',
            );
          }
        } catch (_) {
          // If parsing fails, use default message
        }
        throw RateLimitException(
          'Rate limit exceeded. Please wait a few minutes before trying again.',
        );
      } else if (response.statusCode >= 500) {
        throw Exception(
          'The AI service is temporarily unavailable. Please try again in a few moments.',
        );
      } else {
        // Try to extract error message from response
        String errorMessage = 'API request failed';
        try {
          final errorBody = jsonDecode(response.body) as Map<String, dynamic>?;
          final error = errorBody?['error'] as Map<String, dynamic>?;
          if (error != null) {
            errorMessage = error['message'] as String? ?? errorMessage;
          }
        } catch (_) {
          errorMessage = 'API request failed with status ${response.statusCode}';
        }
        throw Exception(errorMessage);
      }
    } on TimeoutException {
      rethrow;
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Unexpected error: $e');
    }
  }
}

/// Exception for timeout errors
class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);
  
  @override
  String toString() => message;
}

/// Exception for rate limit errors
class RateLimitException implements Exception {
  final String message;
  RateLimitException(this.message);
  
  @override
  String toString() => message;
}

