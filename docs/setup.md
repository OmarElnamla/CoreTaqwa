# Setup

Commands run in the project folder. On this PC, Flutter is not on PATH, so first run this in each new PowerShell window:

```powershell
$env:Path = "$HOME\dev\flutter\bin;$env:Path"
```

## A. Run the app with the local Supabase

Nothing is sent over the internet, and emails arrive in a test inbox.

1. Start Docker Desktop.
2. Start Supabase:
   ```powershell
   npx supabase start
   ```
   The output shows a **publishable key** (`sb_publishable_...`). It also shows a secret key: do not copy that one anywhere.
3. If `config/env.json` does not exist, copy `config/env.example.json` to `config/env.json` and fill in:
   - `SUPABASE_URL`: `http://10.0.2.2:54321` (how the Android emulator reaches your PC)
   - `SUPABASE_PUBLISHABLE_KEY`: the publishable key from step 2
   - `SUPPORT_EMAIL`: can stay empty. Only a release build needs it, see [launch.md](launch.md)
4. Start an Android emulator, then run:
   ```powershell
   flutter run --dart-define-from-file=config/env.json
   ```
5. Read the 6-digit codes at <http://127.0.0.1:54324>.
6. When you finish: `npx supabase stop`. Your local data is kept.

The sample courses in `supabase/seed.sql` are added when the local database is first created. `npx supabase db reset` rebuilds the database and adds them again, but it also **deletes your local accounts and progress**. The hosted project never gets the sample courses.

To add new sample data and keep your local accounts, run this in Git Bash. It is safe to repeat:

```bash
docker exec -i supabase_db_coretaqwa psql -U postgres < supabase/seed.sql
```

Tests:

```powershell
flutter analyze
flutter test
npx supabase test db
```

## B. Set up the hosted Supabase project

Needed for real phones and real emails. Never paste a password or secret key into chat or into the repository.

### 1. Create the project
1. Sign in at <https://supabase.com/dashboard> and choose **New project**.
2. Pick a name and the region closest to your users.
3. Let it generate a database password, and save it in a password manager.

### 2. Create the tables
```powershell
npx supabase login
npx supabase link --project-ref YOUR_PROJECT_REF
npx supabase db push --remote
```
The project ref is the part of the dashboard address after `/project/`. `db push` lists the migrations and asks before applying them.

### 3. Sign-in settings
Open [Sign In / Providers](https://supabase.com/dashboard/project/_/auth/providers):
1. Turn on **Allow anonymous sign-ins**.
2. Keep **Allow new users to sign up** on.
3. Open **Email** and set: **Confirm email** on, minimum password length **8**, password requirements **letters and digits**, email OTP length **6**, email OTP expiration **600** seconds. Also turn on **Secure password change**.
4. In [Database settings](https://supabase.com/dashboard/project/_/database/settings), turn on **Enforce SSL on incoming connections**.

### 4. Email sending (SMTP)
The built-in email service sends 2 emails per hour, only to your own Supabase team, and new free projects cannot edit its templates. So this step is required for the 6-digit codes.

1. Create an account with an email service that offers SMTP. Most ask you to verify a domain you own.
2. In Supabase, open [SMTP settings](https://supabase.com/dashboard/project/_/auth/smtp), turn on custom SMTP, and enter the host, port, user, password and sender address from that service.
3. Open [Rate Limits](https://supabase.com/dashboard/project/_/auth/rate-limits). The email limit becomes 30 per hour with custom SMTP. Raise it before launch.

### 5. Email templates with the code
Open [Email Templates](https://supabase.com/dashboard/project/_/auth/templates). Replace the subject and the whole body of these two:

| Template | Subject | Body: copy all of |
|---|---|---|
| Change email address | `{{ .Token }} رمز التحقق \| Your TaqwaCore code` | `supabase/templates/verify_email.html` |
| Reset password | `{{ .Token }} إعادة تعيين كلمة المرور \| Reset your TaqwaCore password` | `supabase/templates/reset_password.html` |

Type a plain `|` in the subject. New accounts use the **Change email address** template, not "Confirm sign up", because a guest account gains an email.

### 6. Connect the app
1. Open [API Keys](https://supabase.com/dashboard/project/_/settings/api-keys) and copy the **publishable** key.
2. Create `config/env.hosted.json` with the project URL (`https://YOUR_PROJECT_REF.supabase.co`) and that key. The file is git-ignored.
3. Run with it:
   ```powershell
   flutter run --dart-define-from-file=config/env.hosted.json
   ```

### 7. Make yourself an admin
The admin tools are in Profile: Creator applications, Review queue and Reports. An admin can create courses without an application.
1. Create an account in the app.
2. Open the SQL editor in the dashboard and run, with your own email:
   ```sql
   insert into private.admins (user_id)
   select id from auth.users where email = 'YOUR_EMAIL';
   ```

For the local database, run this in Git Bash instead:
```bash
docker exec supabase_db_coretaqwa psql -U postgres -c "insert into private.admins (user_id) select id from auth.users where email = 'YOUR_EMAIL'"
```

Never add the `private` schema to the exposed schemas in the API settings.
