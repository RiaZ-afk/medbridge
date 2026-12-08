import 'dart:convert';
import '../../domain/models/tcm_ai_request.dart';
import '../../domain/models/tcm_ai_response.dart';
import '../prompts/tcm_ai_prompts.dart';
import '../api/llm_api_client.dart';

/// Service for generating TCM AI guidance
class TcmAiService {
  final LlmApiClient? _apiClient;
  final Future<LlmApiClient>? _apiClientFuture;

  TcmAiService({LlmApiClient? apiClient})
      : _apiClient = apiClient,
        _apiClientFuture = null;

  /// Create service with async client initialization
  TcmAiService.async()
      : _apiClient = null,
        _apiClientFuture = LlmApiClient.create();

  /// Get API client (either sync or async)
  Future<LlmApiClient> _getApiClient() async {
    if (_apiClient != null) {
      return _apiClient;
    }
    if (_apiClientFuture != null) {
      return await _apiClientFuture;
    }
    return LlmApiClient.create();
  }

  /// Generate TCM guidance based on user request
  /// 
  /// Returns parsed TcmAiResponse or throws exception
  Future<TcmAiResponse> generateTcmGuidance(TcmAiRequest request) async {
    // Safety check: If user asks for dosing/sourcing, refuse immediately
    if (request.asksForDosingOrSourcing()) {
      throw TcmAiServiceException(
        'I cannot provide specific dosing instructions or sourcing information. '
        'Please consult with a licensed professional for personalized guidance.',
      );
    }

    // Build prompts
    final systemPrompt = TcmAiPrompts.getSystemPrompt();
    final userPrompt = TcmAiPrompts.buildUserPrompt(request);

    try {
      // Get API client (async initialization if needed)
      final apiClient = await _getApiClient();
      
      // Call LLM
      final responseText = await apiClient.chatCompletion(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
        temperature: 0.7,
        maxTokens: 2000,
      );

      // Parse JSON response
      return _parseResponse(responseText);
    } on TimeoutException {
      throw TcmAiServiceException(
        'The request took too long. Please check your internet connection and try again.',
      );
    } on RateLimitException {
      throw TcmAiServiceException(
        'Rate limit exceeded. You have made too many requests too quickly. '
        'Please wait a few minutes before trying again. '
        'If this persists, you may need to upgrade your OpenAI plan.',
      );
    } catch (e) {
      if (e is TcmAiServiceException) {
        rethrow;
      }
      // Provide more user-friendly error messages
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('authentication') || errorString.contains('api key')) {
        throw TcmAiServiceException(
          'Authentication failed. Please check your API key in settings. '
          'Make sure it starts with "sk-" and is valid.',
        );
      } else if (errorString.contains('rate limit')) {
        throw TcmAiServiceException(
          'Rate limit exceeded. Please wait a few minutes before trying again.',
        );
      } else if (errorString.contains('network') || errorString.contains('connection')) {
        throw TcmAiServiceException(
          'Network error. Please check your internet connection and try again.',
        );
      }
      throw TcmAiServiceException(
        'Failed to generate guidance: ${e.toString()}',
      );
    }
  }

  /// Parse JSON response from LLM
  TcmAiResponse _parseResponse(String responseText) {
    try {
      // Clean response text (remove markdown code blocks if present)
      String cleanedText = responseText.trim();
      if (cleanedText.startsWith('```json')) {
        cleanedText = cleanedText.substring(7);
      }
      if (cleanedText.startsWith('```')) {
        cleanedText = cleanedText.substring(3);
      }
      if (cleanedText.endsWith('```')) {
        cleanedText = cleanedText.substring(0, cleanedText.length - 3);
      }
      cleanedText = cleanedText.trim();

      // Parse JSON
      final jsonMap = jsonDecode(cleanedText) as Map<String, dynamic>;
      return TcmAiResponse.fromJson(jsonMap);
    } catch (e) {
      throw TcmAiServiceException(
        'Failed to parse response. The AI may have returned invalid JSON. '
        'Please try again. Error: ${e.toString()}',
      );
    }
  }
}

/// Exception for TCM AI service errors
class TcmAiServiceException implements Exception {
  final String message;
  TcmAiServiceException(this.message);

  @override
  String toString() => message;
}

