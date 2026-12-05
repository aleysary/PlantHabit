# PlantHabit on Supabase

The app uses Supabase for real accounts and saved data. Turn it on or off with
`kUseSupabase` in `lib/config.dart` (off = the offline demo with the demo login).

- Project: **planthabit**, `https://ociixslvqzajnchgnwew.supabase.co`
- App code: `lib/data/repositories/supabase.dart`, wired up in `lib/main.dart`
- Package: `supabase_flutter` (run `flutter pub get`, then a full `flutter run`)

## Tables (all with row level security: users only see their own rows)

| Table | What it holds | Stories |
|---|---|---|
| `profiles` | username (unique), email, `is_admin`, appearance `settings` (JSON). Created automatically at sign-up. | 1-4, 25, 26 |
| `habits` | each habit, its plant, pot and frequency; `archived_at` when removed | 5-9 |
| `completions` | one row per check-in; primary key blocks duplicates for the same habit and day | 10-12, 17, 18 |
| `badges` | earned badges; each badge stored once | 19-21 |

Users can't make themselves admin. To give someone the App Updates screen, set
`is_admin = true` on their row in **Table Editor → profiles**.

## Dashboard settings

- **Authentication → Sign In / Providers → Email → Confirm email:** off lets new
  users log straight in. Left on, they must click the email link first.
- **Authentication → Emails → Reset Password:** add `{{ .Token }}` to the
  template so the email contains the 6-digit code the app asks for.
- Supabase's built-in email sender only allows a few emails per hour. Set up
  custom SMTP for real use.

Progress emails (story 24) and app updates (story 25) still use the demo services.
