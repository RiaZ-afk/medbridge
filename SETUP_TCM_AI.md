# TCM AI Feature Setup Guide

## Quick Start

### 1. Install Dependencies

```bash
flutter pub get
```

This installs:
- `flutter_riverpod` (state management)
- `http` (API calls)

### 2. Set Up API Key

**Option A: Environment Variable (Quick Test)**

```bash
flutter run --dart-define=OPENAI_API_KEY=sk-your-key-here
```

**Option B: Secure Storage (Production)**

1. Add `flutter_secure_storage` to `pubspec.yaml`:
```yaml
dependencies:
  flutter_secure_storage: ^9.0.0
```

2. Update `lib/features/tcm_ai/data/config/api_config.dart`:
```dart
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

static Future<String> getApiKey() async {
  const storage = FlutterSecureStorage();
  final apiKey = await storage.read(key: 'openai_api_key');
  if (apiKey == null || apiKey.isEmpty) {
    throw StateError('API key not found. Please set it in secure storage.');
  }
  return apiKey;
}
```

3. Store API key (one-time setup):
```dart
// In your app initialization
const storage = FlutterSecureStorage();
await storage.write(key: 'openai_api_key', value: 'sk-your-key-here');
```

### 3. Access the Feature

- Open the app
- Tap "TCM AI Guidance" button on the home page
- Enter your concern and generate guidance

## API Key Security

**NEVER commit API keys to git!**

- Use `.gitignore` for any config files
- Use environment variables or secure storage
- Rotate keys regularly
- Use separate keys for dev/prod

## Using Different LLM Providers

The code works with OpenAI-compatible APIs. To use a different provider:q

1. Update base URL in `api_config.dart`:
```dart
static const String defaultBaseUrl = 'https://your-provider-api.com/v1';
```

2. Ensure the API follows OpenAI's chat completion format, or modify `LlmApiClient` accordingly.

## Testing

Run tests:
```bash
flutter test test/features/tcm_ai/
```

## Troubleshooting

**"API key not found"**
- Ensure API key is set via environment variable or secure storage
- Check `ApiConfig.getApiKey()` implementation

**"Failed to parse response"**
- LLM returned invalid JSON
- Check logs for raw response
- Try regenerating

**Network errors**
- Check internet connection
- Verify API endpoint is accessible
- Check API key validity

## Main Prompt Templates

The system uses two main prompts:

1. **System Prompt**: Sets role, safety rules, and style
   - Location: `lib/features/tcm_ai/data/prompts/tcm_ai_prompts.dart`
   - Key rules: No diagnosis, no dosing, always include red flags

2. **User Prompt**: Built from user input
   - Includes main concern, age range, constitution notes
   - Includes content preferences
   - Flags emergency indicators
   - Specifies output format (JSON)

See `tcm_ai_prompts.dart` for full prompt templates.

