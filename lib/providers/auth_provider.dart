import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../data/models/models.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService;

  UserModel? _currentUser;
  bool _isInitialized = false;
  bool _isLoading = false;
  String? _errorMessage;
  bool _hasSeenOnboarding = false;

  AuthProvider({AuthService? authService})
      : _authService = authService ?? AuthService() {
    _initSession();
  }

  // Getters
  UserModel? get currentUser => _currentUser;
  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get hasSeenOnboarding => _hasSeenOnboarding;

  bool get isAuthenticated => _currentUser != null && !_currentUser!.isBanned;
  String get currentRole => _currentUser?.role.toMap() ?? AppConstants.roleUser;
  bool get isModerator => _currentUser?.isModerator ?? false;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isSuspended => _currentUser?.isSuspended ?? false;
  DateTime? get suspendedUntil => _currentUser?.suspendedUntil;
  int get strikes => _currentUser?.strikes ?? 0;
  bool get meetsTrustThreshold => _currentUser?.meetsTrustThreshold ?? false;

  /// Suspended users can view rants, but cannot post, comment, react, or report
  bool get canPost => isAuthenticated && !isSuspended;

  Future<void> _initSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _hasSeenOnboarding = prefs.getBool(AppConstants.keyHasSeenOnboarding) ?? false;
      _currentUser = await _authService.restoreSession();
    } catch (_) {}
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _hasSeenOnboarding = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.keyHasSeenOnboarding, true);
    } catch (_) {}
  }

  Future<bool> login(String emailOrUsername, String password) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authService.login(
        emailOrUsername: emailOrUsername,
        password: password,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred during login. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
    SkillLevel skillLevel = SkillLevel.intermediate,
    String? favoritePaddle,
    String? homeCourt,
    String? bio,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authService.register(
        username: username,
        email: email,
        password: password,
        skillLevel: skillLevel,
        favoritePaddle: favoritePaddle,
        homeCourt: homeCourt,
        bio: bio,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'An error occurred while creating your account. Please try again.';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  /// Updates user profile and refreshes session
  Future<bool> updateProfile({
    String? bio,
    SkillLevel? skillLevel,
    String? favoritePaddle,
    String? homeCourt,
    String? avatarPath,
  }) async {
    if (_currentUser == null) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _authService.updateProfile(
        userId: _currentUser!.id,
        bio: bio,
        skillLevel: skillLevel,
        favoritePaddle: favoritePaddle,
        homeCourt: homeCourt,
        avatarPath: avatarPath,
      );
      _currentUser = updated;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Changes user password
  Future<bool> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    if (_currentUser == null) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.changePassword(
        userId: _currentUser!.id,
        oldPassword: oldPassword,
        newPassword: newPassword,
      );
      _isLoading = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Refreshes current user profile from DB (e.g. after edit profile or strikes update)
  void updateCurrentUser(UserModel user) {
    _currentUser = user;
    notifyListeners();
  }
}
