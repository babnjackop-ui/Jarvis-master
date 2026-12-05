# JARVIS — Blue Holographic Android Starter

## Build on GitHub
1. Create a new GitHub repository and upload the contents of this folder.
2. In Settings → Secrets and variables → Actions, add `OPENAI_API_KEY` with your own API key.
3. Open Actions → Build JARVIS Android APK → Run workflow.
4. Download the `JARVIS-debug-APK` artifact. The workflow currently creates a **release APK** despite the artifact label.

## Features in this starter
- Blue holographic dashboard using artwork extracted from the supplied APK.
- Speech-to-text microphone input and spoken responses.
- Hands-free listening mode while the app is open, with a visible microphone state and stop control.
- OpenAI Responses API integration using a GitHub Actions secret.

## Important limitations
- Hands-free mode is foreground-only; it is not a hidden background microphone or a true wake-word detector.
- Android may stop speech recognition after pauses or system limits. Tap the microphone again if needed.
- The API key is supplied at build time. For a public production app, use a secure backend proxy rather than embedding a long-lived key in an APK.
- This is a fresh Flutter starter, not a byte-for-byte reconstruction of the uploaded APK.
