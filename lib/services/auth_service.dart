import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';
import '../data/models/models.dart';
import '../data/repositories/user_repository.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

class AuthService {
  final UserRepository _userRepository;
  final sb.SupabaseClient? _supabaseClient;
  final Uuid _uuid = const Uuid();

  AuthService({
    UserRepository? userRepository,
    sb.SupabaseClient? supabaseClient,
  })  : _userRepository = userRepository ?? SupabaseUserRepository(client: supabaseClient),
        _supabaseClient = supabaseClient;

  sb.SupabaseClient? get _client {
    if (_supabaseClient != null) return _supabaseClient;
    try {
      return sb.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get _useSupabaseAuth => _userRepository is SupabaseUserRepository && _client != null;

  /// Checks whether a username is available before signup.
  Future<bool> isUsernameAvailable(String username) async {
    final cleanUsername = username.trim();
    if (cleanUsername.isEmpty) return false;

    final repo = _userRepository;
    if (repo is SupabaseUserRepository) {
      return await repo.isUsernameAvailable(cleanUsername);
    }

    final existing = await _userRepository.getUserByUsername(cleanUsername);
    return existing == null;
  }

  /// Registers a new user account via Supabase Auth.
  /// Passes `username`, `skill_level`, `favorite_paddle`, `home_court`, and `bio`
  /// in signup metadata so the `on_auth_user_created` DB trigger creates the `profiles` row.
  Future<UserModel> register({
    required String username,
    required String email,
    required String password,
    SkillLevel skillLevel = SkillLevel.intermediate,
    String? favoritePaddle,
    String? homeCourt,
    String? bio,
  }) async {
    final cleanUsername = username.trim();
    final cleanEmail = email.trim().toLowerCase();

    // 1. Check username availability before signup
    final available = await isUsernameAvailable(cleanUsername);
    if (!available) {
      throw const AuthException('That username is already taken. Try another pickle handle!');
    }

    if (!_useSupabaseAuth) {
      // Fallback for in-memory unit tests when Supabase is not initialized
      final existingByEmail = await _userRepository.getUserByEmail(cleanEmail);
      if (existingByEmail != null) {
        throw const AuthException('An account with this email address already exists.');
      }
      final user = UserModel(
        id: _uuid.v4(),
        username: cleanUsername,
        email: cleanEmail,
        role: UserRole.user,
        skillLevel: skillLevel,
        favoritePaddle: favoritePaddle?.trim().isNotEmpty == true ? favoritePaddle!.trim() : null,
        homeCourt: homeCourt?.trim().isNotEmpty == true ? homeCourt!.trim() : null,
        bio: bio?.trim().isNotEmpty == true ? bio!.trim() : null,
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 0,
        createdAt: DateTime.now(),
      );
      await _userRepository.createUser(user);
      return user;
    }

    final client = _client!;

    try {
      final response = await client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {
          'username': cleanUsername,
          'skill_level': skillLevel.toMap(),
          if (favoritePaddle != null && favoritePaddle.trim().isNotEmpty)
            'favorite_paddle': favoritePaddle.trim(),
          if (homeCourt != null && homeCourt.trim().isNotEmpty)
            'home_court': homeCourt.trim(),
          if (bio != null && bio.trim().isNotEmpty)
            'bio': bio.trim(),
        },
      );

      final authUser = response.user;
      if (authUser == null) {
        throw const AuthException('Sign up failed. Please check your details and try again.');
      }

      // Supabase returns an obfuscated user with empty identities when email is already taken
      // and email confirmations are enabled.
      if (authUser.identities != null && authUser.identities!.isEmpty) {
        throw const AuthException('An account with this email address already exists.');
      }

      // Load the profile created by the `on_auth_user_created` trigger
      final profile = await _userRepository.getUserById(authUser.id);
      if (profile != null) {
        return profile.copyWith(email: cleanEmail);
      }

      // If email confirmation is required or trigger result is not yet visible, return constructed model
      return UserModel(
        id: authUser.id,
        username: cleanUsername,
        email: cleanEmail,
        role: UserRole.user,
        skillLevel: skillLevel,
        favoritePaddle: favoritePaddle?.trim().isNotEmpty == true ? favoritePaddle!.trim() : null,
        homeCourt: homeCourt?.trim().isNotEmpty == true ? homeCourt!.trim() : null,
        bio: bio?.trim().isNotEmpty == true ? bio!.trim() : null,
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 0,
        createdAt: DateTime.now(),
      );
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.message));
    } on sb.PostgrestException catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.message));
    } catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.toString()));
    }
  }

  /// Logs in a user with email and password.
  /// After login, calls `refresh_my_status()` and loads the profile.
  /// Banned users are signed out immediately with a clear error message.
  /// Suspended users stay signed in so the UI displays the suspension banner.
  Future<UserModel> login({
    required String emailOrUsername,
    required String password,
  }) async {
    final cleanInput = emailOrUsername.trim();

    if (!_useSupabaseAuth) {
      UserModel? user;
      if (cleanInput.contains('@')) {
        user = await _userRepository.getUserByEmail(cleanInput.toLowerCase());
      } else {
        user = await _userRepository.getUserByUsername(cleanInput);
      }
      if (user == null) {
        throw const AuthException('No account found with this email or username.');
      }
      if (user.status == UserStatus.banned) {
        throw const AuthException(
          'This account has been permanently banned from Picklerant for serious community rule violations.',
        );
      }
      if (user.status == UserStatus.suspended &&
          user.suspendedUntil != null &&
          DateTime.now().isAfter(user.suspendedUntil!)) {
        user = user.copyWith(status: UserStatus.active, clearSuspendedUntil: true);
        await _userRepository.updateStatus(user.id, UserStatus.active);
      }
      return user;
    }

    final client = _client!;

    if (!cleanInput.contains('@')) {
      throw const AuthException('Please sign in using your email address and password.');
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: cleanInput.toLowerCase(),
        password: password,
      );

      final authUser = response.user;
      if (authUser == null) {
        throw const AuthException('Invalid email or password.');
      }

      // 1. Refresh caller status on the server (auto-clears expired suspensions)
      try {
        await client.rpc('refresh_my_status');
      } catch (_) {}

      // 2. Load the user's profile from `public.profiles`
      final profile = await _userRepository.getUserById(authUser.id);
      if (profile == null) {
        await client.auth.signOut();
        throw const AuthException('Account profile not found. Please contact a court administrator.');
      }

      // 3. Banned users must be signed out immediately with a clear message
      if (profile.status == UserStatus.banned) {
        await client.auth.signOut();
        throw const AuthException(
          'This account has been permanently banned from Picklerant for serious community rule violations.',
        );
      }

      // 4. Suspended users stay signed in (UI shows suspension banner & restricts posting)
      return profile.copyWith(email: authUser.email ?? cleanInput.toLowerCase());
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.message));
    } on sb.PostgrestException catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.message));
    } catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.toString()));
    }
  }

  /// Restores active session from `Supabase.instance.client.auth.currentSession`.
  /// Calls `refresh_my_status()` and loads the profile. Signs out immediately if banned.
  Future<UserModel?> restoreSession() async {
    if (!_useSupabaseAuth) {
      return null;
    }

    final client = _client!;
    final session = client.auth.currentSession;
    final authUser = session?.user ?? client.auth.currentUser;
    if (session == null || authUser == null) {
      return null;
    }

    try {
      try {
        await client.rpc('refresh_my_status');
      } catch (_) {}

      final profile = await _userRepository.getUserById(authUser.id);
      if (profile == null) {
        await client.auth.signOut();
        return null;
      }

      if (profile.status == UserStatus.banned) {
        await client.auth.signOut();
        return null;
      }

      return profile.copyWith(email: authUser.email ?? profile.email);
    } catch (_) {
      return null;
    }
  }

  /// Updates the user's profile information in `public.profiles`.
  Future<UserModel> updateProfile({
    required String userId,
    String? bio,
    SkillLevel? skillLevel,
    String? favoritePaddle,
    String? homeCourt,
    String? avatarPath,
  }) async {
    final user = await _userRepository.getUserById(userId);
    if (user == null) {
      throw const AuthException('User not found.');
    }

    final updated = user.copyWith(
      bio: bio?.trim(),
      skillLevel: skillLevel ?? user.skillLevel,
      favoritePaddle: favoritePaddle?.trim(),
      homeCourt: homeCourt?.trim(),
      avatarPath: avatarPath ?? user.avatarPath,
    );

    await _userRepository.updateUser(updated);
    return updated;
  }

  /// Changes the user's password using Supabase's `auth.updateUser`.
  /// Verifies `oldPassword` first if an active Supabase session exists.
  Future<void> changePassword({
    required String userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    if (newPassword.trim().length < 8) {
      throw const AuthException('New password must be at least 8 characters long.');
    }

    if (!_useSupabaseAuth) {
      final user = await _userRepository.getUserById(userId);
      if (user == null) {
        throw const AuthException('User not found.');
      }
      return;
    }

    final client = _client!;
    final currentUser = client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('You must be signed in to change your password.');
    }

    try {
      // Verify old password if email is available
      final email = currentUser.email;
      if (email != null && email.isNotEmpty && oldPassword.isNotEmpty) {
        try {
          await client.auth.signInWithPassword(
            email: email,
            password: oldPassword,
          );
        } on sb.AuthException {
          throw const AuthException('Current password does not match.');
        }
      }

      await client.auth.updateUser(
        sb.UserAttributes(password: newPassword.trim()),
      );
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(_mapSupabaseAuthError(e.message));
    } catch (e) {
      throw AuthException('Failed to update password: $e');
    }
  }

  /// Signs out from Supabase Auth.
  Future<void> logout() async {
    if (_useSupabaseAuth) {
      await _client!.auth.signOut();
    }
  }

  String _mapSupabaseAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('profiles_username_key') ||
        (lower.contains('duplicate key') && lower.contains('username')) ||
        lower.contains('username is already taken')) {
      return 'That username is already taken. Try another pickle handle!';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already exists') ||
        (lower.contains('duplicate key') && lower.contains('email'))) {
      return 'An account with this email address already exists.';
    }
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid email or password')) {
      return 'Invalid email or password. Check your grip and try again!';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please confirm your email address before signing in (or disable "Confirm email" in Supabase Auth settings).';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    return raw;
  }
}
