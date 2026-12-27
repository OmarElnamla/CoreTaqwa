# Google sign-in: setup

The app is ready. The button "Continue with Google" appears once you have a **client ID** from Google. It is free and takes about 20 minutes.

The client ID is public and may be in the app. The **client secret** is not: never put it in the app, the repository or a chat. This app does not need it on the phone.

## 1. Create the Google project
1. Open [Google Cloud Console](https://console.cloud.google.com/), and create a project named `CoreTaqwa`.
2. Open [Google Auth Platform](https://console.cloud.google.com/auth/overview) and choose **Get started**. App name: `CoreTaqwa`. Support email: your support address. Audience: **External**.
3. Under **Branding**, add the `privacy.html` and `terms.html` addresses from [launch.md](launch.md), step 4. You can do this later.
4. Under **Data access**, add only `openid`, `userinfo.email` and `userinfo.profile`. With more than these, Google wants to review the app.
5. Under **Audience**, the app starts in **Testing**, and only the test users you list can sign in. Add your own Google address there. Choose **Publish app** before you invite testers.

## 2. Create the client IDs
Under [Clients](https://console.cloud.google.com/auth/clients), choose **Create client**.

**Web application** (one). Name: `Supabase`. Add this redirect address: `https://YOUR_PROJECT_REF.supabase.co/auth/v1/callback`. Copy its client ID. This is the one the app uses, also on Android.

**Android** (one for each signing key). Package name: `com.omarelnamla.coretaqwa`. Google recognises the app by the SHA-1 fingerprint of the key that signed it:

| Name | When | Where the SHA-1 is |
|---|---|---|
| `Android debug` | Now, for `flutter run` on this PC | Command 1 |
| `Android upload` | After you made the upload key ([launch.md](launch.md), step 5) | Command 2 |
| `Android Play` | After the first upload to Google Play | Play Console, **App integrity**, **App signing**: "App signing key certificate" |

```powershell
# Command 1
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$HOME\.android\debug.keystore" -alias androiddebugkey -storepass android

# Command 2, asks for your password
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -list -v -keystore "$HOME\coretaqwa-upload.jks" -alias upload
```

Do not forget the third one. Without it, Google sign-in works on your PC but fails for everyone who installs the app from Google Play.

## 3. Tell Supabase
In your hosted project:
1. Open [Sign In / Providers](https://supabase.com/dashboard/project/_/auth/providers), **Google**, and turn it on.
2. **Client IDs**: the web client ID first, then the Android ones, separated by commas.
3. **Client Secret**: if the page asks for it, paste the secret of the web client there, and nowhere else.
4. Leave **Skip nonce check** off.
5. On the same page, turn on **Allow manual linking**. It lets a guest become a Google account.

## 4. Tell the app
Add the **web** client ID to `config/env.json`, and to `config/release.json` for the release:

```json
"GOOGLE_WEB_CLIENT_ID": "1234567890-abc.apps.googleusercontent.com"
```

Without this line the button stays hidden, and email accounts work as before.

## 5. Try it
Use a phone, or an emulator image with **Google Play**, with a Google account added in the phone's settings.

- [ ] As a guest, watch a part of a lesson. Then Profile, Create account, Continue with Google. The progress is still there
- [ ] Log out, continue as a new guest, and log in with the same Google account. The app warns that the guest's progress will be lost
- [ ] Log out and log in again with Google. The course and the nickname are still there
- [ ] Create an account by email first, then use Google with the same address. Both open the same account
- [ ] Closing Google's window shows no error
- [ ] Delete account asks for the Google account. Another Google account is refused

**The window closes at once and nothing happens?** Google reports a wrong setup as "canceled", so the app cannot show a better message. Check the package name, the SHA-1 of the key you built with, and that the app has the **web** client ID, not the Android one. A change can take some minutes.

### With the local Supabase
In `supabase/config.jsonc`, set `external.google.enabled` to `true`, `client_id` to your web client ID and `secret` to any text. Then run `npx supabase stop` and `npx supabase start`. Do not commit this change.

## iPhone later
The button is hidden on iOS. It needs an iOS client ID, and Apple's rules usually ask for "Sign in with Apple" next to it.

## Sources
- [Supabase: Google login](https://supabase.com/docs/guides/auth/social-login/auth-google) and [linking accounts](https://supabase.com/docs/guides/auth/auth-identity-linking)
- [google_sign_in for Android](https://pub.dev/packages/google_sign_in_android)
- [Google's button rules](https://developers.google.com/identity/branding-guidelines)
