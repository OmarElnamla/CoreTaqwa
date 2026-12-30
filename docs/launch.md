# Launch guide

What the owner does to publish CoreTaqwa on Google Play, in order. Never paste a password, key or keystore into chat or commit it.

The slowest part is step 8. A personal Play account created after 13 November 2023 needs **12 testers for 14 days in a row** before the app can go public, so find the testers early.

## 1. Support address
Create a separate email address for the app, for example a new Gmail. Everyone can see it in the privacy policy and on Google Play. You promise to answer deletion requests there within 7 days, so read it often.

## 2. Hosted Supabase
1. Follow [setup.md](setup.md), part B. It includes your own email service (SMTP), without which nobody can sign up.
2. In [Rate Limits](https://supabase.com/dashboard/project/_/auth/rate-limits), raise **anonymous sign-ins** from 30 to 100 per hour. The limit counts per internet address, so 30 would stop a school class on one Wi-Fi. Raise the email limit to what your email service allows.
3. Check in **Database > Extensions** that `pg_cron` is on, and in **Integrations > Cron** that the jobs `delete-old-guests` and `delete-old-sign-in-log` exist.
4. Choose the plan. Free is enough for your own tests, but a free project **pauses after 1 week without use** and has no backups to download. Recommended before step 8: the Pro plan, with daily backups kept for 7 days. See [pricing](https://supabase.com/pricing).

If you ever keep backups or logs longer than 30 days, change the privacy policy first.

For the AI helper, do [ai-helper.md](ai-helper.md) as well: two keys in the dashboard, and `npx supabase functions deploy course-chat`.

## 3. Release settings
Create `config/release.json`. Git ignores it.

```json
{
  "SUPABASE_URL": "https://your-project-ref.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "sb_publishable_...",
  "SUPPORT_EMAIL": "the address from step 1",
  "GOOGLE_WEB_CLIENT_ID": "from google-sign-in.md, or leave it empty"
}
```

For "Continue with Google", follow [google-sign-in.md](google-sign-in.md). Its last fingerprint comes from Play Console after your first upload in step 8.

A release build shows only an error page if the address is missing or the URL is not https.

## 4. Public web pages
Google Play needs the privacy policy and the deletion page on the web.

1. Read `assets/legal/` and `tool/legal/` in both languages. Ask a lawyer who knows your country's rules to check them. The texts were written by an AI from what the app does, and are not legal advice.
2. On GitHub, create a new **public** repository named `coretaqwa-legal`, completely empty.
3. Write the pages:
   ```powershell
   dart run tool/legal_pages.dart YOUR_SUPPORT_ADDRESS
   ```
4. Upload the three files from `build/legal` to that repository, or ask Claude to push them.
5. In that repository open **Settings > Pages**, choose **Deploy from a branch**, branch `main`, folder `/ (root)`, and save.
6. After a few minutes, open these on your phone:
   - `https://omarelnamla.github.io/coretaqwa-legal/privacy.html`
   - `https://omarelnamla.github.io/coretaqwa-legal/terms.html`
   - `https://omarelnamla.github.io/coretaqwa-legal/delete.html`

When a text changes, change the date at its top, write and upload the pages again, and release a new app version.

## 5. Upload key
This key proves that an update comes from you. Run this once in PowerShell, and choose a password when it asks:

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore "$HOME\coretaqwa-upload.jks" -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then create `android/key.properties`. Git ignores it. Use forward slashes in the path:

```properties
storePassword=YOUR_PASSWORD
keyPassword=YOUR_PASSWORD
keyAlias=upload
storeFile=C:/Users/YOU/coretaqwa-upload.jks
```

Keep a copy of the `.jks` file and its password somewhere safe outside this PC, such as a password manager.

## 6. Build
Raise the number after `+` in `version:` in `pubspec.yaml` for every upload, for example `1.0.0+2`. Google Play refuses a number it has seen.

```powershell
flutter build appbundle --release --dart-define-from-file=config/release.json
```

The file is `build/app/outputs/bundle/release/app-release.aab`. To try the same version on your own phone first, connect it by USB and run:

```powershell
flutter run --release --dart-define-from-file=config/release.json
```

Go through [phase-5-checklist.md](phase-5-checklist.md) on that phone.

## 7. Google Play Console
Create the app in [Play Console](https://play.google.com/console): name **CoreTaqwa**, app, free. Turn on Play App Signing when asked. Then fill in **App content**:

| Form | Answer |
|---|---|
| Privacy policy | The `privacy.html` address |
| Ads | No. The app has no ads of its own. Ads inside the YouTube player come from YouTube |
| Sign-in details | A test account with a nickname and one published course, made only for Google. Explain in English: "Guests can use everything except creating courses. Use this account for the Create tab" |
| Target audience | 13 and over. Do not choose younger groups: the terms say 13, and children's apps have extra rules |
| Content rating | Answer honestly that users create content that others see, and that there is reporting, blocking and review before publishing |
| Data deletion | The `delete.html` address |

**Data safety** form. These answers follow from what the app stores. You are responsible for them, so check them:

| Data | Collected | Shared | Required | Purpose |
|---|---|---|---|---|
| Email address | Yes | No | Optional | Account management, app functionality (shown on the profile only if the person turns it on) |
| Name (with "Continue with Google", the real name in an application to make courses, and the name on a certificate) | Yes | No | Optional | Account management, app functionality |
| User IDs (random ID, nickname) | Yes | No | Required | App functionality, account management |
| App interactions (watched parts, pages read in books, quiz and entrance exam results, right or wrong for each question, study times, blocks) | Yes | Yes, with YouTube: the videos you play | Required | App functionality, analytics (creators see the progress of their learners) |
| Photos (profile picture, certificate design, course cover) | Yes | No | Optional | App functionality |
| Files and docs, audio, videos (books and recordings that a creator uploads) | Yes | No | Optional | App functionality |
| Other user-generated content (courses, quizzes, intro pages, group links, typed answers, private notes, reviews, profile texts and links, feedback, reports, applications) | Yes | No | Optional | App functionality |
| Device or other IDs | Yes, by the YouTube player | Yes, with YouTube | Required | App functionality |

- Search words are used only to answer the search and are not saved, which Google calls ephemeral processing.
- The AI helper sends public titles and descriptions from YouTube to Groq, and the creator's messages in the chat and the course so far, without emails, links and phone numbers. Nothing else about the user. For a quiz it also sends a text that the creator pastes, cleaned in the same way. The chat and the text are not saved. In the content rating or AI questions, say that the app creates text with AI, and that users can report it in the app.
- A question to the help assistant is "Other user-generated content". It goes to Groq, which works on your behalf, and neither the app nor the server saves it. A report about an answer is saved.
- Encrypted in transit: yes.
- Users can ask for deletion: yes.
- Supabase and the email service work on your behalf, which Google does not count as sharing. The YouTube player runs in a web view inside the app, which Google does count.

**Store listing** needs an icon (`store/play_icon_512.png`), a 1024 x 500 feature graphic (`store/feature_graphic.png`) and 2 to 8 phone screenshots. Take the screenshots on your phone with your own published courses. Never use "YouTube" in the app name or icon.

## 8. Testing
1. **Internal testing**: upload the `.aab` and install it from the link on your own phone. This works within minutes.
2. **Closed testing**: add at least 12 testers. They must accept the invitation and stay in for 14 days in a row.
3. In the dashboard, apply for **production access** and answer the questions about your test.

Skip 2 and 3 only if your account is older than 13 November 2023 or belongs to an organisation.

## 9. After launch

**Every few days**: check the review queue, the reports and the feedback in the app, and the support inbox.

**Someone asks by email to delete an account.** The message must come from the address of the account. In Supabase open **Authentication > Users**, search for the address, open the user and choose **Delete user**. This deletes everything the app would delete. The sign-in log keeps the address for up to 30 more days, as the privacy policy says. Answer within 7 days.

**Someone asks for a copy of their data.** Ask Claude for the SQL. There is no button for it.

**Closing the account of someone who breaks the terms.** First remove their courses in the app with a reason. Then, in **Authentication > Users**, open the user and choose **Ban user**. They can no longer log in. An open session can last up to one more hour.

**Many strange guests appear.** Lower the anonymous sign-in limit first. If that is not enough, add a CAPTCHA.

**A new version changes the database.** Run `npx supabase db push --remote` before you publish the app version that needs it.

## Sources
- Google Play: [testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465), [app content](https://support.google.com/googleplay/android-developer/answer/9859455), [data safety](https://support.google.com/googleplay/android-developer/answer/10787469), [sign-in details](https://support.google.com/googleplay/android-developer/answer/15748846), [account deletion](https://support.google.com/googleplay/android-developer/answer/13327111), [store graphics](https://support.google.com/googleplay/android-developer/answer/9866151)
- [YouTube branding rules](https://developers.google.com/youtube/terms/branding-guidelines) and [developer policies](https://developers.google.com/youtube/terms/developer-policies)
- [Flutter: Android release](https://docs.flutter.dev/deployment/android)
- [Supabase: going to production](https://supabase.com/docs/guides/deployment/going-into-prod)
