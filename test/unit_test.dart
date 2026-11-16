import 'package:flutter_test/flutter_test.dart';
import 'package:picklerant/core/utils/password_hasher.dart';
import 'package:picklerant/core/utils/validators.dart';
import 'package:picklerant/core/utils/date_formatter.dart';
import 'package:picklerant/data/models/models.dart';

void main() {
  group('PasswordHasher Tests', () {
    test('generateSalt returns valid hex string with expected length', () {
      final salt1 = PasswordHasher.generateSalt();
      final salt2 = PasswordHasher.generateSalt();

      expect(salt1, isNotEmpty);
      expect(salt2, isNotEmpty);
      expect(salt1, isNot(equals(salt2)));
      // Default 16 bytes = 32 hex chars
      expect(salt1.length, equals(32));
      expect(RegExp(r'^[a-f0-9]+$').hasMatch(salt1), isTrue);
    });

    test('hashPassword produces consistent SHA-256 hash for same input', () {
      const password = 'SuperSecretPickle123!';
      final salt = PasswordHasher.generateSalt();

      final hash1 = PasswordHasher.hashPassword(password, salt);
      final hash2 = PasswordHasher.hashPassword(password, salt);

      expect(hash1, equals(hash2));
      expect(hash1.length, equals(64)); // SHA-256 is 64 hex characters
    });

    test('different salts produce different hashes for same password', () {
      const password = 'SharedPassword!';
      final salt1 = PasswordHasher.generateSalt();
      final salt2 = PasswordHasher.generateSalt();

      final hash1 = PasswordHasher.hashPassword(password, salt1);
      final hash2 = PasswordHasher.hashPassword(password, salt2);

      expect(hash1, isNot(equals(hash2)));
    });

    test('verifyPassword returns true for correct password and false for wrong', () {
      const correctPw = 'DinkChampion2026!';
      const wrongPw = 'WrongPassword!';
      final salt = PasswordHasher.generateSalt();
      final hash = PasswordHasher.hashPassword(correctPw, salt);

      expect(PasswordHasher.verifyPassword(correctPw, salt, hash), isTrue);
      expect(PasswordHasher.verifyPassword(wrongPw, salt, hash), isFalse);
    });
  });

  group('Validators Tests', () {
    test('validateEmail accepts valid email formats', () {
      expect(Validators.validateEmail('player@pickleball.com'), isNull);
      expect(Validators.validateEmail('user.name+tag@court.org'), isNull);
      expect(Validators.validateEmail('admin@picklerant.com'), isNull);
    });

    test('validateEmail rejects invalid email formats', () {
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('   '), isNotNull);
      expect(Validators.validateEmail(null), isNotNull);
      expect(Validators.validateEmail('plainaddress'), isNotNull);
      expect(Validators.validateEmail('@missingusername.com'), isNotNull);
      expect(Validators.validateEmail('user@domain'), isNotNull);
    });

    test('validatePassword enforces minimum 8 characters', () {
      expect(Validators.validatePassword('short'), isNotNull);
      expect(Validators.validatePassword('1234567'), isNotNull);
      expect(Validators.validatePassword(''), isNotNull);
      expect(Validators.validatePassword(null), isNotNull);

      expect(Validators.validatePassword('12345678'), isNull);
      expect(Validators.validatePassword('LongerSecretPassword!'), isNull);
    });

    test('validateUsername enforces 3-20 alphanumeric characters and underscores', () {
      // Valid usernames
      expect(Validators.validateUsername('dink_master'), isNull);
      expect(Validators.validateUsername('court123'), isNull);
      expect(Validators.validateUsername('Dan'), isNull);
      expect(Validators.validateUsername('a_123456789012345678'), isNull); // 20 chars

      // Invalid: too short (< 3)
      expect(Validators.validateUsername('ab'), isNotNull);
      expect(Validators.validateUsername(''), isNotNull);
      expect(Validators.validateUsername(null), isNotNull);

      // Invalid: too long (> 20)
      expect(Validators.validateUsername('this_username_is_way_too_long_for_picklerant'), isNotNull);

      // Invalid characters: spaces, hyphens, special symbols
      expect(Validators.validateUsername('dink master'), isNotNull);
      expect(Validators.validateUsername('paddle-banger'), isNotNull);
      expect(Validators.validateUsername('pickle!pro'), isNotNull);
      expect(Validators.validateUsername('user@home'), isNotNull);
    });

    test('validateRequired works correctly', () {
      expect(Validators.validateRequired(null, 'Title'), equals('Title is required.'));
      expect(Validators.validateRequired('   ', 'Title'), equals('Title is required.'));
      expect(Validators.validateRequired('Valid text', 'Title'), isNull);
    });
  });

  group('DateFormatter Tests', () {
    test('timeAgo formats recent times correctly', () {
      final now = DateTime.now();

      expect(DateFormatter.timeAgo(now.subtract(const Duration(seconds: 30))), equals('just now'));
      expect(DateFormatter.timeAgo(now.subtract(const Duration(minutes: 5))), equals('5m ago'));
      expect(DateFormatter.timeAgo(now.subtract(const Duration(hours: 3))), equals('3h ago'));
      expect(DateFormatter.timeAgo(now.subtract(const Duration(days: 4))), equals('4d ago'));
    });
  });

  group('Models & Enums Unit Tests', () {
    test('UserModel serialization and trust threshold logic', () {
      final now = DateTime.now();
      final user = UserModel(
        id: 'u_101',
        username: 'test_player',
        email: 'test@player.com',
        passwordHash: 'hash123',
        salt: 'salt123',
        role: UserRole.user,
        skillLevel: SkillLevel.advanced,
        approvedRantCount: 2,
        createdAt: now,
      );

      expect(user.meetsTrustThreshold, isFalse); // < 3 approved rants
      final updated = user.copyWith(approvedRantCount: 3);
      expect(updated.meetsTrustThreshold, isTrue); // >= 3 approved rants

      final map = user.toMap();
      final fromMapUser = UserModel.fromMap(map);
      expect(fromMapUser.id, equals(user.id));
      expect(fromMapUser.username, equals(user.username));
      expect(fromMapUser.role, equals(UserRole.user));
    });

    test('RantModel serialization and anonymous visibility helper', () {
      final now = DateTime.now();
      final rant = RantModel(
        id: 'r_101',
        authorId: 'u_101',
        title: 'Heated Kitchen Debate',
        body: 'Was my foot touching the line on the erne?',
        moodTag: MoodTag.salty,
        category: RantCategory.kitchenViolations,
        intensity: 4,
        isAnonymous: true,
        status: RantStatus.pending,
        createdAt: now,
        updatedAt: now,
      );

      final map = rant.toMap();
      expect(map['is_anonymous'], equals(1));
      expect(map['mood_tag'], equals('Salty'));
      expect(map['category'], equals('Kitchen Violations'));

      final reconstructed = RantModel.fromMap(map);
      expect(reconstructed.id, equals(rant.id));
      expect(reconstructed.isAnonymous, isTrue);
      expect(reconstructed.intensity, equals(4));
    });
  });
}
