import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

class PasswordHasher {
  PasswordHasher._();

  /// Generates a cryptographically secure random hex salt.
  static String generateSalt([int length = 16]) {
    final random = Random.secure();
    final values = List<int>.generate(length, (i) => random.nextInt(256));
    return values.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Hashes a password with a per-user salt using SHA-256.
  static String hashPassword(String password, String salt) {
    final combined = '$salt:$password';
    final bytes = utf8.encode(combined);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  /// Verifies if a raw password matches the stored hash for a given salt.
  static bool verifyPassword(String password, String salt, String expectedHash) {
    final computedHash = hashPassword(password, salt);
    return computedHash.toLowerCase() == expectedHash.toLowerCase();
  }
}
