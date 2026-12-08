# TCM AI Feature

## Overview

The TCM AI feature provides educational, non-diagnostic Traditional Chinese Medicine guidance based on user input. It uses LLM (Large Language Model) APIs to generate structured responses with strong safety guardrails.

## Features

- **Input Form**: Users can enter their main concern, age range, constitution notes, and time course
- **Content Toggles**: Users can choose to include food suggestions, acupressure points, and herb information
- **Language Support**: English, Chinese, or bilingual output
- **Structured Response**: JSON-formatted output with:
  - TCM Lens Summary
  - Possible Patterns (not diagnoses)
  - Questions to Consider
  - Lifestyle and Food Suggestions
  - Acupressure Points (safe, external only)
  - Herb Information (educational only, no dosing)
  - Red Flags / When to Seek Care
  - Disclaimer
- **Save to Journal**: Responses can be saved locally for later reference
- **Safety Guardrails**: 
  - No diagnosis or treatment claims
  - No dosing instructions
  - No sourcing information
  - Emergency symptom detection
  - Conservative approach for children/teens

## Setup Instructions

### 1. Install Dependencies

Run:
```bash
flutter pub get
```

This will install:
- `flutter_riverpod` for state management
- `http` for API calls

### 2. Configure API Keys

**IMPORTANT**: Never commit API keys to the repository.

#### Option 1: Environment Variables (Development)

For development, you can use environment variables:

```bash
# Run with API key
flutter run --dart-define=OPENAI_API_KEY=your_api_key_here

# Or set in your IDE's run configuration
```

#### Option 2: Secure Storage (Recommended for Production)

For production, implement secure storage:

1. **Android**: Use `flutter_secure_storage` or store in `android/local.properties` (gitignored)
2. **iOS**: Use `flutter_secure_storage` or store in `ios/Runner/Info.plist` (gitignored)

Update `lib/features/tcm_ai/data/config/api_config.dart` to read from secure storage:

```dart
// Example with flutter_secure_storage:
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

static Future<String> getApiKey() async {
  const storage = FlutterSecureStorage();
  final apiKey = await storage.read(key: 'openai_api_key');
  if (apiKey == null || apiKey.isEmpty) {
    throw StateError('API key not found in secure storage');
  }
  return apiKey;
}
```

#### Option 3: Using Different LLM Providers

The code is designed to work with OpenAI-compatible APIs. To use a different provider:

1. Update `ApiConfig.defaultBaseUrl` with your provider's base URL
2. Ensure the API follows OpenAI's chat completion format
3. Or modify `LlmApiClient` to match your provider's API structure

### 3. Access the Feature

The TCM AI feature is accessible from:
- **Home Page**: "TCM AI Guidance" button
- Direct navigation: `TcmAiInputScreen`

## Architecture

```
lib/features/tcm_ai/
├── domain/
│   └── models/
│       ├── tcm_ai_request.dart      # Request model
│       └── tcm_ai_response.dart     # Response model
├── data/
│   ├── api/
│   │   └── llm_api_client.dart     # LLM API client
│   ├── config/
│   │   └── api_config.dart          # API configuration
│   ├── prompts/
│   │   └── tcm_ai_prompts.dart      # Prompt templates
│   ├── repositories/
│   │   └── tcm_ai_journal_repository.dart  # Journal storage
│   └── services/
│       └── tcm_ai_service.dart      # Main service
├── state/
│   └── tcm_ai_providers.dart        # Riverpod providers
└── ui/
    └── screens/
        ├── tcm_ai_input_screen.dart    # Input form
        └── tcm_ai_results_screen.dart   # Results display
```

## Usage

### Basic Usage

1. Navigate to TCM AI screen
2. Enter main concern (required)
3. Optionally fill in age range, constitution notes, time course
4. Toggle content preferences
5. Select language preference
6. Tap "Generate Guidance"
7. View structured results
8. Optionally save to journal

### Safety Features

The system automatically:
- Detects emergency symptoms and prioritizes urgent care guidance
- Refuses requests for dosing or sourcing information
- Applies extra conservative approach for children/teens
- Always includes red flags section
- Includes disclaimers in all responses

## Testing

### Unit Tests

Run tests:
```bash
flutter test
```

Test files:
- `test/features/tcm_ai/data/services/tcm_ai_service_test.dart`
- `test/features/tcm_ai/data/prompts/tcm_ai_prompts_test.dart`

### Mock Service

For UI testing, use the mock service:
```dart
final mockService = MockTcmAiService();
```

## API Response Format

The LLM must return JSON in this format:

```json
{
  "tcm_lens_summary": "Educational summary...",
  "possible_patterns": ["Pattern 1", "Pattern 2"],
  "questions_to_consider": ["Question 1", "Question 2"],
  "lifestyle_and_food": [
    {"title": "...", "details": "..."}
  ],
  "acupressure": [
    {"point": "LI4", "where": "...", "how": "...", "caution": "..."}
  ],
  "herb_info": [
    {"category": "...", "notes": "...", "safety": "..."}
  ],
  "red_flags": ["Red flag 1", "Red flag 2"],
  "disclaimer": "Educational disclaimer..."
}
```

## Troubleshooting

### "API key not found" Error

- Ensure API key is set via environment variable or secure storage
- Check `ApiConfig.getApiKey()` implementation

### "Failed to parse response" Error

- The LLM may have returned invalid JSON
- Check the raw response in logs
- Try regenerating the response

### Network Timeout

- Default timeout is 60 seconds
- Adjust in `LlmApiClient.chatCompletion()` if needed

## Security Notes

- **Never commit API keys** to version control
- Use secure storage for production
- Validate all user input
- Sanitize responses before display
- Implement rate limiting for production use

## Future Enhancements

- Streaming responses for better UX
- Support for more LLM providers
- Journal entry viewing/editing
- Export journal entries
- Offline mode with cached responses

