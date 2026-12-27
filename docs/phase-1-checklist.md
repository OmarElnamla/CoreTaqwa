# Phase 1: manual test checklist

Use a real phone or an emulator. Do it once in Arabic and once in English.

## Guest
- [ ] First launch follows the device language
- [ ] Changing the language in onboarding switches text and direction at once
- [ ] "Start" opens Home without asking for personal data
- [ ] Closing and reopening the app goes straight to Home, in the same language
- [ ] With airplane mode on, reopening still goes to Home
- [ ] "Leave guest session" warns first, and Cancel changes nothing

## Create an account
- [ ] The Create tab explains why an account is needed
- [ ] The email with the 6-digit code arrives and is readable in both languages
- [ ] A wrong code shows a message and clears the field
- [ ] "Send a new code" works after the countdown
- [ ] Closing the app after the code but before the password asks for the password again
- [ ] An email that already has an account offers login

## Nickname
- [ ] Arabic and English nicknames both work
- [ ] A taken, too short or reserved nickname is explained
- [ ] The profile shows the note "Your email is hidden from other users"

## Log in and out
- [ ] Logging out opens "Welcome back"
- [ ] Logging back in shows the same nickname
- [ ] A wrong password shows one general message
- [ ] "Forgot password?" works, and the old password stops working
- [ ] A guest who logs in is warned that progress will not transfer

## Look and accessibility
- [ ] Arabic: back arrow on the right, tabs start from the right
- [ ] Dark and light themes are readable on every screen
- [ ] The largest system text size does not cut off text
- [ ] TalkBack reads buttons and error messages

## Known issues and limits

- Hosted Supabase and real email delivery are untested. Everything ran on the local Supabase.
- iOS is untested, because building for iOS needs a Mac.
- The app icon is still the Flutter default.
- The privacy policy and terms are a placeholder page. The real texts are needed before launch.
- The login session is stored unencrypted in the app's private storage, which is Supabase's default. Other apps cannot read it, and backups are off.
- Changing the email address of an existing account is not included, because it was not requested.
- A guest who logs in to another account leaves an unused guest record in the database. A nightly job deletes it after 180 days without use.
