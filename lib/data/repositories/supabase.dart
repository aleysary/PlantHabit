// Supabase-backed implementations of the PlantHabit repositories.
//
// Project: planthabit (https://ociixslvqzajnchgnwew.supabase.co)
// Tables:  profiles, habits, completions, badges — every table has row level
//          security, so each user can only read and change their own rows.
// Wired up in lib/main.dart (kUseSupabase).
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import 'repositories.dart';

/// Project URL and publishable key. The publishable key is safe to ship in
/// the app: row level security decides what each signed-in user can touch.
const kSupabaseUrl = 'https://ociixslvqzajnchgnwew.supabase.co';
const kSupabasePublishableKey = 'sb_publishable_uPtLFsNGRcy1rWrI0z_pqw_HSUPBTo2';

SupabaseClient get _db => Supabase.instance.client;

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String _friendlyAuth(AuthException e) {
  final msg = e.message.toLowerCase();
  if (msg.contains('invalid login') || msg.contains('invalid credentials')) {
    return 'Email or password is incorrect.';
  }
  if (msg.contains('email not confirmed')) {
    return 'Confirm your email first. Check your inbox for the link we sent.';
  }
  if (msg.contains('already registered') || msg.contains('already been registered')) {
    return 'An account with this email already exists.';
  }
  if (msg.contains('password should be') || msg.contains('weak password')) {
    return 'Choose a stronger password (8+ characters).';
  }
  if (msg.contains('rate limit') || e.statusCode == '429') {
    return 'Too many attempts. Try again in a few minutes.';
  }
  if (msg.contains('token has expired') || msg.contains('invalid') && msg.contains('otp') || msg.contains('token') && msg.contains('invalid')) {
    return 'That code is invalid or has expired.';
  }
  if (msg.contains('database error saving new user')) {
    return 'That username is taken. Try another.';
  }
  return e.message.isEmpty ? 'Something went wrong. Please try again.' : e.message;
}

VerdantException _friendlyDb(PostgrestException e) => VerdantException(
      e.code == '23505' ? 'That already exists.' : 'We couldn’t reach your garden. Check your connection and try again.',
    );

// ------------------------------------------------------------------- auth

class SupabaseAuthRepository implements AuthRepository {
  Future<UserProfile> _profile(User u) async {
    try {
      final row = await _db.from('profiles').select().eq('id', u.id).maybeSingle();
      if (row != null) {
        return UserProfile(
          uid: u.id,
          username: row['username'] as String,
          email: row['email'] as String,
          createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
          isAdmin: (row['is_admin'] as bool?) ?? false,
        );
      }
    } on PostgrestException catch (e) {
      throw _friendlyDb(e);
    }
    // The sign-up trigger creates the profile, so this is only a fallback.
    return UserProfile(
      uid: u.id,
      username: (u.userMetadata?['username'] as String?) ?? (u.email ?? 'gardener').split('@').first,
      email: u.email ?? '',
      createdAt: DateTime.tryParse(u.createdAt)?.toLocal() ?? DateTime.now(),
    );
  }

  @override
  Future<UserProfile?> currentUser() async {
    final u = _db.auth.currentUser;
    if (u == null) return null;
    try {
      return await _profile(u);
    } on VerdantException {
      return null;
    }
  }

  @override
  Future<UserProfile> register({required String username, required String email, required String password}) async {
    final name = username.trim();
    final e = email.trim().toLowerCase();
    if (name.length < 3) throw const VerdantException('Username must be at least 3 characters.');
    if (name.length > 30) throw const VerdantException('Username must be 30 characters or fewer.');
    if (!_emailRe.hasMatch(e)) throw const VerdantException('That email doesn’t look right.');
    if (password.length < 8) throw const VerdantException('Password must be at least 8 characters.');

    try {
      final free = await _db.rpc('username_available', params: {'name': name});
      if (free != true) throw const VerdantException('That username is taken. Try another.');
    } on PostgrestException catch (err) {
      throw _friendlyDb(err);
    }

    try {
      final res = await _db.auth.signUp(email: e, password: password, data: {'username': name});
      final user = res.user;
      if (user == null) throw const VerdantException('Something went wrong. Please try again.');
      if (res.session == null) {
        // "Confirm email" is turned on in the Supabase dashboard.
        throw const VerdantException('Account created. Check your email to confirm it, then log in.');
      }
      return _profile(user);
    } on AuthException catch (err) {
      throw VerdantException(_friendlyAuth(err));
    }
  }

  @override
  Future<UserProfile> signIn({required String email, required String password}) async {
    try {
      final res = await _db.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);
      return _profile(res.user!);
    } on AuthException catch (e) {
      throw VerdantException(_friendlyAuth(e));
    }
  }

  @override
  Future<void> signOut() => _db.auth.signOut();

  @override
  Future<void> requestPasswordReset(String email) async {
    final e = email.trim().toLowerCase();
    if (!_emailRe.hasMatch(e)) throw const VerdantException('Enter a valid email address.');
    try {
      await _db.auth.resetPasswordForEmail(e);
    } on AuthException catch (err) {
      throw VerdantException(_friendlyAuth(err));
    }
  }

  /// Verifies the 6-digit code from the reset email, then sets the new
  /// password. (The "Reset Password" email template must include {{ .Token }}.)
  @override
  Future<void> confirmPasswordReset({required String email, required String code, required String newPassword}) async {
    if (newPassword.length < 8) throw const VerdantException('Password must be at least 8 characters.');
    try {
      await _db.auth.verifyOTP(type: OtpType.recovery, email: email.trim().toLowerCase(), token: code.trim());
      await _db.auth.updateUser(UserAttributes(password: newPassword));
      // The reset flow ends on a "done" screen and the user logs in fresh.
      await _db.auth.signOut();
    } on AuthException catch (e) {
      throw VerdantException(_friendlyAuth(e));
    }
  }
}

// ----------------------------------------------------------------- garden

Map<String, dynamic> _habitRow(String uid, Habit h) => {
      'user_id': uid,
      'id': h.id,
      'template_id': h.templateId,
      'name': h.name,
      'description': h.description,
      'category': h.category,
      'icon_key': h.iconKey,
      'species_id': h.speciesId,
      'pot_id': h.potId,
      'frequency': h.frequency.toJson(),
      'plant_name': h.plantName,
      'created_at': h.createdAt.toUtc().toIso8601String(),
      'archived_at': h.archivedAt?.toUtc().toIso8601String(),
    };

Habit _habitFromRow(Map<String, dynamic> r) => Habit.fromJson({
      'id': r['id'],
      'templateId': r['template_id'],
      'name': r['name'],
      'description': r['description'],
      'category': r['category'],
      'iconKey': r['icon_key'],
      'speciesId': r['species_id'],
      'potId': r['pot_id'],
      'frequency': r['frequency'],
      'createdAt': DateTime.parse(r['created_at'] as String).toLocal().toIso8601String(),
      'plantName': r['plant_name'],
      'archivedAt': r['archived_at'] == null ? null : DateTime.parse(r['archived_at'] as String).toLocal().toIso8601String(),
    });

String _dateOnly(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class SupabaseGardenRepository implements GardenRepository {
  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (e) {
      throw _friendlyDb(e);
    }
  }

  @override
  Future<List<Habit>> loadHabits(String uid) => _guard(() async {
        final rows = await _db.from('habits').select().eq('user_id', uid).order('created_at');
        return rows.map(_habitFromRow).toList();
      });

  @override
  Future<void> saveHabit(String uid, Habit habit) =>
      _guard(() => _db.from('habits').upsert(_habitRow(uid, habit), onConflict: 'user_id,id'));

  @override
  Future<List<Completion>> loadCompletions(String uid) => _guard(() async {
        final rows = await _db.from('completions').select().eq('user_id', uid);
        return rows
            .map((r) => Completion(
                  id: r['id'] as String,
                  habitId: r['habit_id'] as String,
                  // A `date` column parses to local midnight, matching Days.of().
                  day: DateTime.parse(r['day'] as String),
                  recordedAt: DateTime.parse(r['recorded_at'] as String).toLocal(),
                ))
            .toList();
      });

  /// The primary key (user_id, id) with id = <habitId>-<yyyymmdd> blocks a
  /// second check-in for the same habit and day (story 12).
  @override
  Future<void> addCompletion(String uid, Completion c) async {
    try {
      await _db.from('completions').insert({
        'user_id': uid,
        'id': c.id,
        'habit_id': c.habitId,
        'day': _dateOnly(c.day),
        'recorded_at': c.recordedAt.toUtc().toIso8601String(),
      });
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw const VerdantException('Already logged today.');
      throw _friendlyDb(e);
    }
  }

  @override
  Future<void> removeCompletion(String uid, String completionId) =>
      _guard(() => _db.from('completions').delete().eq('user_id', uid).eq('id', completionId));

  @override
  Future<List<EarnedBadge>> loadBadges(String uid) => _guard(() async {
        final rows = await _db.from('badges').select().eq('user_id', uid);
        return rows
            .map((r) => EarnedBadge(
                  badgeId: r['badge_id'] as String,
                  earnedAt: DateTime.parse(r['earned_at'] as String).toLocal(),
                ))
            .toList();
      });

  /// Keyed by badge id, so a badge is only ever stored once (story 19).
  @override
  Future<void> saveBadge(String uid, EarnedBadge badge) => _guard(() => _db.from('badges').upsert(
        {'user_id': uid, 'badge_id': badge.badgeId, 'earned_at': badge.earnedAt.toUtc().toIso8601String()},
        onConflict: 'user_id,badge_id',
        ignoreDuplicates: true,
      ));

  @override
  Future<AppSettings> loadSettings(String uid) => _guard(() async {
        final row = await _db.from('profiles').select('settings').eq('id', uid).maybeSingle();
        final raw = row?['settings'];
        return raw is Map ? AppSettings.fromJson(Map<String, dynamic>.from(raw)) : const AppSettings();
      });

  @override
  Future<void> saveSettings(String uid, AppSettings settings) =>
      _guard(() => _db.from('profiles').update({'settings': settings.toJson()}).eq('id', uid));
}
