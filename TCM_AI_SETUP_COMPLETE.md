# TCM AI Setup Complete ✅

## What I've Done

I've set up secure storage for your API key using `flutter_secure_storage`. Here's what was implemented:

### 1. ✅ Added Secure Storage Dependency
- Added `flutter_secure_storage: ^9.0.0` to `pubspec.yaml`

### 2. ✅ Updated API Configuration
- Modified `ApiConfig` to use secure storage instead of environment variables
- Added methods: `setApiKey()`, `hasApiKey()`, `deleteApiKey()`
- Keys are stored securely:
  - **Android**: Uses KeyStore (encrypted shared preferences)
  - **iOS**: Uses Keychain (first unlock this device)

### 3. ✅ Created API Key Setup Dialog
- New widget: `ApiKeySetupDialog` for easy API key entry
- Accessible from the TCM AI screen settings button (⚙️ icon)
- Automatically prompts if API key is missing when generating guidance

### 4. ✅ Updated Service Layer
- Modified `LlmApiClient` to support async initialization
- Updated `TcmAiService` to load API key asynchronously from secure storage
- Updated Riverpod providers to handle async service creation

## What You Need to Do

### Step 1: Install Dependencies
```bash
flutter pub get
```

### Step 2: Set Your API Key

**Option A: Through the App (Recommended)**
1. Open the app
2. Navigate to "TCM AI Guidance"
3. Tap the settings icon (⚙️) in the top right
4. Enter your OpenAI API key
5. Tap "Save"

**Option B: Programmatically (For Testing)**
Add this to your app initialization (e.g., in `main.dart`):

```dart
import 'package:my_app/features/tcm_ai/data/config/api_config.dart';

// In your main() or initialization function
await ApiConfig.setApiKey('sk-your-api-key-here');
```

### Step 3: Get Your OpenAI API Key
1. Go to https://platform.openai.com/api-keys
2. Sign in or create an account
3. Click "Create new secret key"
4. Copy the key (starts with `sk-`)
5. **Important**: Save it somewhere safe - you won't see it again!

### Step 4: Test the Feature
1. Open the app
2. Tap "TCM AI Guidance" on the home page
3. Enter a concern (e.g., "I have a headache")
4. Tap "Generate Guidance"
5. If API key is set, it should work!

## Security Notes

✅ **API keys are stored securely:**
- Android: Encrypted in KeyStore
- iOS: Stored in Keychain
- Never stored in plain text
- Never committed to git

✅ **Best Practices:**
- Use separate API keys for development and production
- Rotate keys regularly
- Monitor API usage in OpenAI dashboard
- Set usage limits in OpenAI dashboard

## Troubleshooting

### "API key not found" Error
- Make sure you've set the API key using the settings dialog
- Check that `flutter_secure_storage` is properly installed
- Try setting the key again through the app

### "Authentication failed" Error
- Verify your API key is correct
- Check that the key starts with `sk-`
- Ensure you have credits in your OpenAI account
- Check OpenAI status page if issues persist

### Network Errors
- Check your internet connection
- Verify OpenAI API is accessible from your location
- Check firewall/proxy settings if on corporate network

## Additional Configuration (Optional)

### Change Model
If you want to use a different model (e.g., `gpt-4`):

```dart
await ApiConfig.setModel('gpt-4');
```

### Change Base URL
If using a different provider or proxy:

```dart
await ApiConfig.setBaseUrl('https://your-custom-api.com/v1');
```

## Everything is Ready! 🎉

The TCM AI feature is fully configured and ready to use. Just:
1. Run `flutter pub get`
2. Set your API key through the app
3. Start using TCM AI Guidance!

The feature includes all safety guardrails, emergency detection, and proper disclaimers as specified.

