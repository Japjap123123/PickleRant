import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/password_hasher.dart';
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
  final Uuid _uuid = const Uuid();

  AuthService({UserRepository? userRepository})
      : _userRepository = userRepository ?? SqliteUserRepository();

  /// Registers a new regular user account.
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

    // Check duplicate username
    final existingUserByUsername = await _userRepository.getUserByUsername(cleanUsername);
    if (existingUserByUsername != null) {
      throw const AuthException('That username is already taken. Try another pickle handle!');
    }

    // Check duplicate email
    final existingUserByEmail = await _userRepository.getUserByEmail(cleanEmail);
    if (existingUserByEmail != null) {
      throw const AuthException('An account with this email address already exists.');
    }

    // Generate random salt and salted SHA-256 hash
    final salt = PasswordHasher.generateSalt();
    final passwordHash = PasswordHasher.hashPassword(password, salt);

    final user = UserModel(
      id: _uuid.v4(),
      username: cleanUsername,
      email: cleanEmail,
      passwordHash: passwordHash,
      salt: salt,
      role: UserRole.user,
      skillLevel: skillLevel,
      favoritePaddle: favoritePaddle?.trim().isNotEmpty == true ? favoritePaddle!.trim() : null,
      homeCourt: homeCourt?.trim().isNotEmpty == true ? homeCourt!.trim() : null,
      bio: bio?.trim().isNotEmpty == true ? bio!.trim() : null,
      strikes: 0,
      status: UserStatus.active,
      approvedRantCount: 0, // Starts at 0, subject to trust rule
      createdAt: DateTime.now(),
    );

    await _userRepository.createUser(user);

    // Persist session
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyUserId, user.id);

    return user;
  }

  /// Logs in a user using email or username.
  Future<UserModel> login({
    required String emailOrUsername,
    required String password,
  }) async {
    final cleanInput = emailOrUsername.trim();

    // Look up by email or username
    UserModel? user;
    if (cleanInput.contains('@')) {
      user = await _userRepository.getUserByEmail(cleanInput.toLowerCase());
    } else {
      user = await _userRepository.getUserByUsername(cleanInput);
    }

    if (user == null) {
      throw const AuthException('No account found with this email or username.');
    }

    // Check password
    final isValid = PasswordHasher.verifyPassword(password, user.salt, user.passwordHash);
    if (!isValid) {
      throw const AuthException('Incorrect password. Check your grip and try again!');
    }

    // Banned check: banned users CANNOT log in
    if (user.status == UserStatus.banned) {
      throw const AuthException(
        'This account has been permanently banned from Picklerant for serious community rule violations.',
      );
    }

    // Suspension check: auto-clear if expired, otherwise permit login with restricted posting
    if (user.status == UserStatus.suspended) {
      if (user.suspendedUntil != null && DateTime.now().isAfter(user.suspendedUntil!)) {
        // Auto-clear expired suspension
        user = user.copyWith(
          status: UserStatus.active,
          clearSuspendedUntil: true,
        );
        await _userRepository.updateStatus(user.id, UserStatus.active);
      }
    }

    // Persist session
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyUserId, user.id);

    return user;
  }

  /// Restores active session on app launch.
  Future<UserModel?> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUserId = prefs.getString(AppConstants.keyUserId);
    if (savedUserId == null || savedUserId.isEmpty) {
      return null;
    }

    var user = await _userRepository.getUserById(savedUserId);
    if (user == null || user.status == UserStatus.banned) {
      await prefs.remove(AppConstants.keyUserId);
      return null;
    }

    // Auto-clear expired suspension on restore
    if (user.status == UserStatus.suspended &&
        user.suspendedUntil != null &&
        DateTime.now().isAfter(user.suspendedUntil!)) {
      user = user.copyWith(
        status: UserStatus.active,
        clearSuspendedUntil: true,
      );
      await _userRepository.updateStatus(user.id, UserStatus.active);
    }

    return user;
  }

  /// Updates the user's profile information.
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

  /// Changes the user's password after verifying the existing password
  Future<void> changePassword({
    required String userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    final user = await _userRepository.getUserById(userId);
    if (user == null) {
      throw const AuthException('User not found.');
    }

    final isValid = PasswordHasher.verifyPassword(oldPassword, user.salt, user.passwordHash);
    if (!isValid) {
      throw const AuthException('Current password does not match.');
    }

    if (newPassword.trim().length < 8) {
      throw const AuthException('New password must be at least 8 characters long.');
    }

    final newSalt = PasswordHasher.generateSalt();
    final newHash = PasswordHasher.hashPassword(newPassword.trim(), newSalt);

    final updated = user.copyWith(
      passwordHash: newHash,
      salt: newSalt,
    );

    await _userRepository.updateUser(updated);
  }

  /// Clears user session.
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyUserId);
  }
}
