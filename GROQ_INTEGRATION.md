# Groq API Integration Guide

## Overview
Your app now uses **Groq API** instead of Gemini for AI features. Groq is:
- ✅ **100% Free** (no credit card required)
- ✅ **Super Fast** (faster than Gemini 1.5 Flash)
- ✅ **High Quality** (uses Llama 3, Gemma 2, Mixtral models)
- ✅ **OpenAI-compatible API** (easy to use)

## Step 1: Get Your Free API Key

1. Go to **https://console.groq.com/keys**
2. Log in with Google or GitHub
3. Click **"Create API Key"**
4. Copy the key (starts with `gsk_...`)

## Step 2: Add Your API Key

Open `lib/core/secrets.dart` and replace the placeholder:

```dart
static const List<String> _kGroq = [
  'gsk_',  // Replace this line with your actual key
  'xxxxxxxx',  // Remove this line
];
```

Should become:

```dart
static const List<String> _kGroq = [
  'gsk_YourActualKeyHere123456789',
];
```

## Step 3: Test It!

Run your app and go to the **AI Coach** feature. It will now use Groq API automatically.

## Available Models

The app is configured to use `gemma2-9b-it` (similar to Gemini 1.5 Flash).

You can change the model in `lib/services/groq_service.dart`:

```dart
GroqService({
  String? apiKey,
  this.model = 'gemma2-9b-it',  // Change this
})
```

**Recommended models:**
- `gemma2-9b-it` - Very fast & smart (default, closest to Gemini Flash)
- `llama3-70b-8192` - Stronger model (similar to Gemini Pro)
- `mixtral-8x7b-32768` - Fast + strong alternative

## What Changed?

### Files Modified:
1. ✅ `lib/core/secrets.dart` - Added Groq API key
2. ✅ `lib/services/groq_service.dart` - New Groq service (replaces Gemini)
3. ✅ `lib/services/ai_coach_service_gemini.dart` - Updated to use Groq
4. ✅ `pubspec.yaml` - Added `http` package

### Files Kept (for future use):
- `lib/services/gemini_direct_service.dart` - Old Gemini service (not used anymore)

## Troubleshooting

### Error: "Groq API error (401)"
- Your API key is invalid or missing
- Make sure you copied the full key from https://console.groq.com/keys

### Error: "Groq API error (429)"
- You hit the free tier rate limit (very generous, usually not an issue)
- Wait a few seconds and try again

### JSON Parse Errors
- The model returned invalid JSON
- Try adding more context to your prompt or switching to `llama3-70b-8192`

## Cost Comparison

| Service | Free Tier | Speed | Quality |
|---------|-----------|-------|---------|
| Groq | ✅ Unlimited* | ⚡ Super fast | ⭐⭐⭐⭐ |
| Gemini | ✅ 60 req/min | 🚀 Fast | ⭐⭐⭐⭐⭐ |
| OpenAI | ❌ Paid only | 🐢 Slower | ⭐⭐⭐⭐⭐ |

\* Groq free tier has rate limits but they're very generous for development

## Next Steps

Want to enhance your AI integration?

1. **Add streaming responses** - Real-time chat-like experience
2. **Multi-turn conversations** - Remember chat history
3. **Use it with Firebase Functions** - Secure server-side calls
4. **Add fallback to Gemini** - Use Groq first, fallback if it fails

Let me know if you need help with any of these!

---

**Need help?** Check the Groq docs: https://console.groq.com/docs
