import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/password_hasher.dart';
import '../data/database/database_helper.dart';
import '../data/models/models.dart';

class SeedService {
  static const String keyIsSeeded = 'picklerant_is_seeded_v1';
  final DatabaseHelper _dbHelper;
  final Uuid _uuid = const Uuid();

  SeedService({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  Future<bool> isSeeded() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(keyIsSeeded) ?? false;
  }

  Future<void> seedIfNeeded() async {
    final seeded = await isSeeded();
    if (!seeded) {
      await seedData();
    }
  }

  Future<void> resetDemoData() async {
    await _dbHelper.clearAllData();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyIsSeeded);
    await seedData();
  }

  Future<void> seedData() async {
    final db = await _dbHelper.database;

    await db.transaction((txn) async {
      final now = DateTime.now();

      // ==========================================
      // 1. SEED USERS
      // ==========================================
      String makeHash(String password, String salt) =>
          PasswordHasher.hashPassword(password, salt);

      // Admin
      final adminSalt = PasswordHasher.generateSalt();
      final adminUser = UserModel(
        id: 'user_admin_01',
        username: 'pickle_czar',
        email: 'admin@picklerant.com',
        passwordHash: makeHash('Admin123!', adminSalt),
        salt: adminSalt,
        role: UserRole.admin,
        bio: 'Supreme commissioner of Picklerant courts. Keep it in the kitchen.',
        skillLevel: SkillLevel.pro,
        favoritePaddle: 'Selkirk Vanguard Power Air',
        homeCourt: 'Pecan Grove Pickleball Center',
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 15,
        createdAt: now.subtract(const Duration(days: 60)),
      );

      // Moderators
      final mod1Salt = PasswordHasher.generateSalt();
      final mod1User = UserModel(
        id: 'user_mod_01',
        username: 'court_judge',
        email: 'mod1@picklerant.com',
        passwordHash: makeHash('Mod12345!', mod1Salt),
        salt: mod1Salt,
        role: UserRole.moderator,
        bio: 'Zero tolerance for foot faults and phantom line calls.',
        skillLevel: SkillLevel.advanced,
        favoritePaddle: 'Joola Perseus 3S',
        homeCourt: 'Sunset Park Courts',
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 9,
        createdAt: now.subtract(const Duration(days: 45)),
      );

      final mod2Salt = PasswordHasher.generateSalt();
      final mod2User = UserModel(
        id: 'user_mod_02',
        username: 'kitchen_police',
        email: 'mod2@picklerant.com',
        passwordHash: makeHash('Mod12345!', mod2Salt),
        salt: mod2Salt,
        role: UserRole.moderator,
        bio: 'Step into the NVZ on a volley and I will blow the whistle.',
        skillLevel: SkillLevel.advanced,
        favoritePaddle: 'CRBN 1X Power Series',
        homeCourt: 'Metro Sports Complex',
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 8,
        createdAt: now.subtract(const Duration(days: 40)),
      );

      // Regular User 1: Pro player
      final u1Salt = PasswordHasher.generateSalt();
      final user1 = UserModel(
        id: 'user_reg_01',
        username: 'dink_master',
        email: 'dink@picklerant.com',
        passwordHash: makeHash('User1234!', u1Salt),
        salt: u1Salt,
        role: UserRole.user,
        bio: 'Resetting bangers since 2018. DUPR 5.2.',
        skillLevel: SkillLevel.pro,
        favoritePaddle: 'Paddletek Bantam TKO-CX',
        homeCourt: 'Memorial Park Courts',
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 12,
        createdAt: now.subtract(const Duration(days: 35)),
      );

      // Regular User 2: Heated player with 2 strikes
      final u2Salt = PasswordHasher.generateSalt();
      final user2 = UserModel(
        id: 'user_reg_02',
        username: 'banger_bill',
        email: 'bill@picklerant.com',
        passwordHash: makeHash('User1234!', u2Salt),
        salt: u2Salt,
        role: UserRole.user,
        bio: 'Drive every ball. Speedups are a lifestyle.',
        skillLevel: SkillLevel.advanced,
        favoritePaddle: 'Gearbox Pro Power Elongated',
        homeCourt: 'Eastside Rec Center',
        strikes: 2, // 2 strikes - one away from suspension
        status: UserStatus.active,
        approvedRantCount: 7,
        createdAt: now.subtract(const Duration(days: 30)),
      );

      // Regular User 3: Suspended user
      final u3Salt = PasswordHasher.generateSalt();
      final user3 = UserModel(
        id: 'user_reg_03',
        username: 'salty_sam',
        email: 'sam@picklerant.com',
        passwordHash: makeHash('User1234!', u3Salt),
        salt: u3Salt,
        role: UserRole.user,
        bio: 'Every call against me was clearly inside the line.',
        skillLevel: SkillLevel.intermediate,
        favoritePaddle: 'Engage Pursuit Pro EX',
        homeCourt: 'Sunset Park Courts',
        strikes: 3,
        status: UserStatus.suspended,
        suspendedUntil: now.add(const Duration(days: 7)), // 7 days suspension
        approvedRantCount: 4,
        createdAt: now.subtract(const Duration(days: 28)),
      );

      // Regular User 4: Brand-new user with 0 approved rants (Trust rule subject)
      final u4Salt = PasswordHasher.generateSalt();
      final user4 = UserModel(
        id: 'user_reg_04',
        username: 'rookie_reese',
        email: 'reese@picklerant.com',
        passwordHash: makeHash('User1234!', u4Salt),
        salt: u4Salt,
        role: UserRole.user,
        bio: 'Brand new to pickleball! Just bought a wooden paddle at Walmart.',
        skillLevel: SkillLevel.beginner,
        favoritePaddle: 'Franklin Sports Wooden Starter',
        homeCourt: 'Community Center Gym',
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 0, // 0 approved rants!
        createdAt: now.subtract(const Duration(days: 2)),
      );

      // Regular User 5: Intermediate active player
      final u5Salt = PasswordHasher.generateSalt();
      final user5 = UserModel(
        id: 'user_reg_05',
        username: 'volley_val',
        email: 'val@picklerant.com',
        passwordHash: makeHash('User1234!', u5Salt),
        salt: u5Salt,
        role: UserRole.user,
        bio: 'Scorpion counter specialist. Love high energy doubles.',
        skillLevel: SkillLevel.intermediate,
        favoritePaddle: 'Six Zero Double Black Diamond',
        homeCourt: 'Pecan Grove Pickleball Center',
        strikes: 0,
        status: UserStatus.active,
        approvedRantCount: 6,
        createdAt: now.subtract(const Duration(days: 20)),
      );

      final users = [adminUser, mod1User, mod2User, user1, user2, user3, user4, user5];
      for (final u in users) {
        await txn.insert('users', u.toMap());
      }

      // ==========================================
      // 2. SEED GLOSSARY (25 terms)
      // ==========================================
      final glossary = [
        {'term': 'Dink', 'definition': 'A soft shot hit from near the non-volley zone line that arcs gently over the net into the opponents kitchen.'},
        {'term': 'Kitchen (NVZ)', 'definition': 'The 7-foot Non-Volley Zone extending from both sides of the net where volleying the ball out of the air is illegal.'},
        {'term': 'Erne', 'definition': 'An advanced shot where a player jumps outside or around the kitchen boundary to volley the ball out of the air legally.'},
        {'term': 'ATP (Around the Post)', 'definition': 'A shot hit from wide outside the sideline that travels around the outside of the net post rather than over the net.'},
        {'term': 'Third Shot Drop', 'definition': 'A soft arc shot hit from near the baseline on the third shot of a rally designed to land in the kitchen so the serving team can approach the net.'},
        {'term': 'Banger', 'definition': 'A player who relies almost entirely on hard, high-velocity drives and fast pace rather than soft dinking.'},
        {'term': 'Stacking', 'definition': 'A doubles strategy where partners arrange themselves so each player stays on their preferred side (forehand/backhand) regardless of score.'},
        {'term': 'Volley', 'definition': 'Hitting the ball in the air before it bounces on the court surface.'},
        {'term': 'Lob', 'definition': 'A high, deep shot aimed over the heads of opponents at the kitchen line to force them back to the baseline.'},
        {'term': 'Baseline', 'definition': 'The boundary line at the very back of each side of the court, 22 feet from the net.'},
        {'term': 'Line Call', 'definition': 'Determining whether a ball landed in or out; in pickleball, players call their own side, and any ball touching the line is IN (except NVZ on serve).'},
        {'term': 'Pickle', 'definition': 'A humorous phrase yelled to warn other players that a game is about to begin or when a server is ready.'},
        {'term': 'Golden Pickle', 'definition': 'Winning an entire game 11-0 on the very first server rotation without giving up a side out or single point.'},
        {'term': 'Paddle Tap', 'definition': 'The universal pickleball courtesy gesture tapping paddles together at the net after a game.'},
        {'term': 'Body Bag', 'definition': 'Colloquial term for hitting an opponent directly with a hard speedup shot in the torso during a rapid firefight.'},
        {'term': 'Bert', 'definition': 'An Erne executed on your partners side of the court, jumping across their boundary line to smash an angle.'},
        {'term': 'Poach', 'definition': 'In doubles, stepping across into your partners court territory to strike a ball meant for them.'},
        {'term': 'Freeze', 'definition': 'A tournament scoring rule where a trailing or leading team must win points exclusively on their serve.'},
        {'term': 'Side Out', 'definition': 'When the serving team loses their serve rotation, awarding service over to the opposing team.'},
        {'term': 'Let', 'definition': 'A replay of a point triggered by court interference, a stray ball rolling into play, or equipment malfunction.'},
        {'term': 'Dead Ball', 'definition': 'The state of the ball when a point has concluded and no further play or challenge can occur.'},
        {'term': 'Falafel', 'definition': 'A dead-hit shot with zero power that flops short into the net due to poor contact.'},
        {'term': 'Scorpion', 'definition': 'A defensive crouch reflex volley where a player drops low with paddle overhead to counter a body banger.'},
        {'term': 'Nasty Nelson', 'definition': 'An intentional serve aimed directly at the non-receiving partner standing at the kitchen to win a point off their body.'},
        {'term': 'Reset', 'definition': 'Absorbing pace from an opponents smash or drive by soft-blocking it gently into the kitchen to neutralize the point.'},
      ];

      for (final g in glossary) {
        await txn.insert('glossary_terms', {
          'id': _uuid.v4(),
          'term': g['term']!,
          'definition': g['definition']!,
        });
      }

      // ==========================================
      // 3. SEED RANTS (28 rants across moods & categories)
      // ==========================================
      final rantSeeds = [
        // 1. Hero Rant / Rant of the Week
        {
          'id': 'rant_001',
          'author_id': user1.id,
          'title': 'The Phantom Line Call at Memorial Park Courts',
          'body': 'Down 9-10 in a competitive DUPR match. I hit a gorgeous third shot drop that kissed the sideline white paint. Chalk literally flew into the air! My opponent casually yells OUT while looking at his watch. Even his own partner looked embarrassed! When did honesty leave rec pickleball?',
          'mood_tag': 'Salty',
          'category': 'Line Disputes',
          'intensity': 5,
          'court_name': 'Memorial Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 1, hours: 4)),
        },
        // 2. Victory Rant
        {
          'id': 'rant_002',
          'author_id': user5.id,
          'title': 'Hit my first legal Erne in an open tournament!',
          'body': 'Been drilling the jump timing for six straight weeks. In game 3 of the semi-finals, opponent kept floating soft dinks crosscourt. I timed the leap, stayed 4 inches clear of the NVZ sideline, and put the ball away at a 90 degree angle! The whole crowd roared!',
          'mood_tag': 'Victory',
          'category': 'Tournament Stories',
          'intensity': 4,
          'court_name': 'Pecan Grove Pickleball Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 2, hours: 3)),
        },
        // 3. Funny Rant
        {
          'id': 'rant_003',
          'author_id': user2.id,
          'title': 'My partner thought "Kitchen" was just court snack bar',
          'body': 'Brought my coworker to play his first game today. I kept yelling "Stay out of the kitchen!" He stopped mid-point, walked off the baseline, and asked where the smoothies were located. We lost 11-1 but I have not laughed this hard in years.',
          'mood_tag': 'Funny',
          'category': 'Kitchen Violations',
          'intensity': 2,
          'court_name': 'Eastside Rec Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 2, hours: 8)),
        },
        // 4. Drama Rant (Anonymous)
        {
          'id': 'rant_004',
          'author_id': user3.id,
          'title': 'People bringing \$300 unapproved paddles to friendly open play',
          'body': 'If you need a Gen 3 delaminated thermoformed paddle with 100 grit surface grit just to beat senior citizens at 7 AM open play, you need a new hobby. We tested his paddle deflection and it sounded like a shotgun blast on every volley. Have some shame.',
          'mood_tag': 'Drama',
          'category': 'Paddle Drama',
          'intensity': 5,
          'court_name': 'Sunset Park Courts',
          'status': 'approved',
          'is_anonymous': 1, // Anonymous! Real author is user3
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 3, hours: 2)),
        },
        // 5. Gear Rant
        {
          'id': 'rant_005',
          'author_id': mod1User.id,
          'title': 'PSA: Wash your grip and replace your edge guard tape',
          'body': 'Saw someone lose their paddle during a fast kitchen firefight today because their overgrip was practically disintegrating into black dust. A \$3 roll of overgrip will save your partner a trip to urgent care. Check your gear before stepping onto court.',
          'mood_tag': 'Gear',
          'category': 'Paddle Drama',
          'intensity': 3,
          'court_name': 'Sunset Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 3, hours: 10)),
        },
        // 6. Question Rant
        {
          'id': 'rant_006',
          'author_id': user5.id,
          'title': 'How do you handle a partner who poaches every single third shot?',
          'body': 'Playing mixed doubles with a player who runs from right court all the way across my face to hit a backhand volley drop into the net on my forehand ball. I tried polite court communication, but they insisted "aggressive stacking wins games". Any tips?',
          'mood_tag': 'Question',
          'category': 'Partner Problems',
          'intensity': 3,
          'court_name': 'Pecan Grove Pickleball Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 4)),
        },
        // 7. Court Conditions
        {
          'id': 'rant_007',
          'author_id': user1.id,
          'title': 'Dead spots near the center net strap at Eastside',
          'body': 'Court 4 has a massive asphalt crack 2 feet behind the kitchen line. If the ball hits it during a soft dink rally, it shoots left at 45 degrees. City parks department has had work orders pending since August. Can we get real court maintenance?',
          'mood_tag': 'Salty',
          'category': 'Court Conditions',
          'intensity': 4,
          'court_name': 'Eastside Rec Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 4, hours: 6)),
        },
        // 8. Good Vibes
        {
          'id': 'rant_008',
          'author_id': user5.id,
          'title': 'Shoutout to the 80-year-old duo teaching high school kids',
          'body': 'Watched two seasoned veterans spend two hours this morning teaching young beginners how to drop third shots and respect the kitchen line. No condescension, just pure love for pickleball. This is why our community is unmatched.',
          'mood_tag': 'Victory',
          'category': 'Good Vibes',
          'intensity': 1,
          'court_name': 'Pecan Grove Pickleball Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 5)),
        },
        // 9. Bad Calls (Anonymous)
        {
          'id': 'rant_009',
          'author_id': user2.id,
          'title': 'Calling a ball out while the opponent is mid-swing',
          'body': 'Rule 6.D.8: Partner communication is allowed, but yelling OUT while your opponents are making their volley play is distraction interference! We had to call over a tournament director because guy claimed he was just "predicting the ball trajectory".',
          'mood_tag': 'Salty',
          'category': 'Bad Calls',
          'intensity': 5,
          'court_name': 'Metro Sports Complex',
          'status': 'approved',
          'is_anonymous': 1,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 5, hours: 4)),
        },
        // 10. Kitchen Violations
        {
          'id': 'rant_010',
          'author_id': mod2User.id,
          'title': 'Your momentum carried you into the kitchen. That is a fault!',
          'body': 'Reminder: Even if you strike the ball legally out of the air while standing behind the line, if your post-swing momentum causes your hat, paddle, shoe toe, or sweat band to touch the NVZ or its border line, IT IS A FAULT. Stop arguing physics.',
          'mood_tag': 'Drama',
          'category': 'Kitchen Violations',
          'intensity': 4,
          'court_name': 'Sunset Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 6)),
        },
        // 11. Banger speedup drama
        {
          'id': 'rant_011',
          'author_id': user2.id,
          'title': 'Speeding up dead off-the-bounce dinks is not a crime',
          'body': 'People at my club complain when I speed up off an ankle-high bounce. If you are not ready for a chest-high volley at the kitchen, work on your hands speed! This is competitive pickleball, not afternoon croquet.',
          'mood_tag': 'Salty',
          'category': 'Partner Problems',
          'intensity': 4,
          'court_name': 'Eastside Rec Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 6, hours: 12)),
        },
        // 12. Funny Partner Story
        {
          'id': 'rant_012',
          'author_id': user1.id,
          'title': 'Double paddle clash cracked both our frames on game point',
          'body': 'Both of us yelled "MINE!" at the exact microsecond for a high pop-up down the center T. We converged like two freight trains and smashed our paddles together so hard both graphite faces shattered. Ball gently drifted into the net. We both collapsed laughing.',
          'mood_tag': 'Funny',
          'category': 'Partner Problems',
          'intensity': 3,
          'court_name': 'Memorial Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 7)),
        },
        // 13. Tournament Story
        {
          'id': 'rant_013',
          'author_id': user5.id,
          'title': 'Surviving the 4-hour rain delay to take Bronze in Mixed 4.0',
          'body': 'Sitting on wet bleachers waiting for courts to dry with leaf blowers tested every ounce of mental stamina. We came back from 3-8 in the tiebreaker by grinding 25-ball dink rallies. My legs are jelly but the medal is shiny!',
          'mood_tag': 'Victory',
          'category': 'Tournament Stories',
          'intensity': 3,
          'court_name': 'Metro Sports Complex',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 8)),
        },
        // 14. Bad Calls Drama
        {
          'id': 'rant_014',
          'author_id': user3.id,
          'title': 'The reverse overturn on court 2',
          'body': 'Server called his own ball out, then his partner called it in, then they debated for 3 minutes and decided to replay the point because "nobody is sure". In pickleball rules, if there is doubt, the ball is IN! Why is this so hard?',
          'mood_tag': 'Salty',
          'category': 'Line Disputes',
          'intensity': 4,
          'court_name': 'Sunset Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 9)),
        },
        // 15. Gear Question
        {
          'id': 'rant_015',
          'author_id': user5.id,
          'title': '14mm vs 16mm core paddle for third shot drop consistency?',
          'body': 'Currently playing with a stiff 14mm paddle and my soft drops keep popping up 6 inches too high. Thinking about switching to a 16mm or adding lead tape to 3 and 9 oclock positions. What do control players recommend?',
          'mood_tag': 'Question',
          'category': 'Paddle Drama',
          'intensity': 2,
          'court_name': 'Pecan Grove Pickleball Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 10)),
        },
        // 16. Pending Rant from rookie_reese (Trust rule pending: 0 approved rants)
        {
          'id': 'rant_016',
          'author_id': user4.id,
          'title': 'My first day holding a pickleball paddle!',
          'body': 'Everyone at the community courts was super welcoming. I had trouble serving underhand at first, but someone showed me the legal waistline arc rule. Can not wait to practice more dinks tomorrow!',
          'mood_tag': 'Victory',
          'category': 'Good Vibes',
          'intensity': 1,
          'court_name': 'Community Center Gym',
          'status': 'pending', // Pending due to new user trust rule!
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(hours: 5)),
        },
        // 17. Pending Rant flagged off-topic (no keywords)
        {
          'id': 'rant_017',
          'author_id': user2.id,
          'title': 'Best tacos in downtown after a long workout',
          'body': 'Anyone know if that food truck on 5th street is still open on Thursday nights? Looking for good salsa and burritos after intense sweat sessions.',
          'mood_tag': 'Question',
          'category': 'Good Vibes',
          'intensity': 1,
          'court_name': 'Eastside Rec Center',
          'status': 'pending', // Pending due to off-topic keyword flag!
          'flagged_off_topic': 1, // Flagged off-topic!
          'is_anonymous': 0,
          'created_at': now.subtract(const Duration(hours: 8)),
        },
        // 18. Pending Rant from rookie_reese (Second submission)
        {
          'id': 'rant_018',
          'author_id': user4.id,
          'title': 'What shoes are safe for outdoor tennis court surfaces?',
          'body': 'I rolled my ankle slightly wearing running shoes on the court during a side-to-side volley rally. An intermediate player told me running shoes have high grip edges that catch. What court shoes do you suggest?',
          'mood_tag': 'Question',
          'category': 'Court Conditions',
          'intensity': 2,
          'court_name': 'Community Center Gym',
          'status': 'pending', // Pending trust rule
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(hours: 3)),
        },
        // 19. Removed Rant with removal reason & strikes
        {
          'id': 'rant_019',
          'author_id': user3.id,
          'title': 'Court 1 referee is a blind cheat and should be fired',
          'body': 'I screamed at the tournament referee for calling my erne illegal. He stole my medal and I hope his car gets towed! Complete incompetence and corruption!',
          'mood_tag': 'Salty',
          'category': 'Line Disputes',
          'intensity': 5,
          'court_name': 'Sunset Park Courts',
          'status': 'removed', // Removed!
          'removal_reason': 'Harassment of tournament officials and unsportsmanlike hostility.',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 12)),
        },
        // 20. Removed Rant: Spam / commercial
        {
          'id': 'rant_020',
          'author_id': user2.id,
          'title': 'Discount crypto trading bots for pickleball enthusiasts',
          'body': 'Earn 500 dollars a day while you play tournaments! Visit my affiliate link to buy tokens and automated crypto trading signals right now!',
          'mood_tag': 'Gear',
          'category': 'Good Vibes',
          'intensity': 1,
          'court_name': 'Eastside Rec Center',
          'status': 'removed', // Removed!
          'removal_reason': 'Commercial spam and unauthorized solicitation.',
          'is_anonymous': 0,
          'flagged_off_topic': 1,
          'created_at': now.subtract(const Duration(days: 15)),
        },
        // 21. Open Reported Rant (Offensive report pending review)
        {
          'id': 'rant_021',
          'author_id': user2.id,
          'title': 'If you lob seniors into the sun you have zero honor',
          'body': 'Watched a pair of 20-year-olds repeatedly lob high rainbow shots directly into the blinding afternoon sun against players with bifocals. Technically legal, morally reprehensible. Play real kitchen dinks instead of trick shots!',
          'mood_tag': 'Drama',
          'category': 'Bad Calls',
          'intensity': 4,
          'court_name': 'Eastside Rec Center',
          'status': 'approved', // Live, but has open reports!
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 1, hours: 10)),
        },
        // 22. Good vibes community tournament
        {
          'id': 'rant_022',
          'author_id': adminUser.id,
          'title': 'Annual Citywide Charity DUPR Scramble announced!',
          'body': 'Registration opens this Saturday at Pecan Grove. All skill levels welcome from beginner 2.5 to open pro bracket. Proceeds go to upgrading lighting on public courts across the district. Lets pack the sidelines!',
          'mood_tag': 'Victory',
          'category': 'Tournament Stories',
          'intensity': 2,
          'court_name': 'Pecan Grove Pickleball Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 11)),
        },
        // 23. Salty Line Call rant
        {
          'id': 'rant_023',
          'author_id': user1.id,
          'title': 'The miraculous baseline recovery that never was',
          'body': 'My deep topspin serve landed squarely inside the baseline. Opponent waited until my partner hit the return, saw his own shot was going out, and belatedly held up his finger saying my serve was out. The delay is what stings!',
          'mood_tag': 'Salty',
          'category': 'Line Disputes',
          'intensity': 4,
          'court_name': 'Memorial Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 13)),
        },
        // 24. Paddle Drama Funny
        {
          'id': 'rant_024',
          'author_id': user5.id,
          'title': 'He licked his paddle face to check texture grit',
          'body': 'We had a player inspect his opponents paddle at the net before the match, and he literally licked his thumb and ran it across the paddle face to see if it had spray grit. We were speechless. Bring a magnifying glass next time!',
          'mood_tag': 'Funny',
          'category': 'Paddle Drama',
          'intensity': 2,
          'court_name': 'Sunset Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 14)),
        },
        // 25. Court Conditions
        {
          'id': 'rant_025',
          'author_id': user2.id,
          'title': 'Leaf blowers at 6:45 AM during dawn shootouts',
          'body': 'Groundskeeper fired up a 120-decibel industrial gas leaf blower 5 feet behind our baseline while we were in the middle of a 30-shot dink rally. Could not hear score calls, out calls, or my own thoughts. Respect the morning players!',
          'mood_tag': 'Salty',
          'category': 'Court Conditions',
          'intensity': 3,
          'court_name': 'Eastside Rec Center',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 16)),
        },
        // 26. Question on ATP technique
        {
          'id': 'rant_026',
          'author_id': user1.id,
          'title': 'Best drill to practice around the post ATP angles?',
          'body': 'Every time I pull an opponent wide and get pushed out of bounds, I hesitate on the around-the-post swing and hit the net post cable. Is it better to slice low or hit flat topspin on an ATP?',
          'mood_tag': 'Question',
          'category': 'Good Vibes',
          'intensity': 2,
          'court_name': 'Memorial Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 18)),
        },
        // 27. Victory: Golden Pickle
        {
          'id': 'rant_027',
          'author_id': user1.id,
          'title': 'Witnessed an authentic Golden Pickle today!',
          'body': 'Court 1 open play. First server stepped up, hit 11 unreturnable dipping serves and baseline third drops in a row. Opponents never got a side out or single point. 11-0 in 6 minutes flat. Legendary.',
          'mood_tag': 'Victory',
          'category': 'Good Vibes',
          'intensity': 3,
          'court_name': 'Memorial Park Courts',
          'status': 'approved',
          'is_anonymous': 0,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 21)),
        },
        // 28. Partner Problems (Anonymous)
        {
          'id': 'rant_028',
          'author_id': user5.id,
          'title': 'Partner keeps giving me unsolicited coaching after EVERY point',
          'body': 'I miss one backhand dink into the tape and my partner proceeds to lecture me for 45 seconds on wrist pronation. We are playing rec paddle stack, not Olympic qualifiers! Just tap paddles and play the next point.',
          'mood_tag': 'Drama',
          'category': 'Partner Problems',
          'intensity': 4,
          'court_name': 'Pecan Grove Pickleball Center',
          'status': 'approved',
          'is_anonymous': 1,
          'flagged_off_topic': 0,
          'created_at': now.subtract(const Duration(days: 22)),
        },
      ];

      for (final r in rantSeeds) {
        await txn.insert('rants', {
          'id': r['id']!,
          'author_id': r['author_id']!,
          'title': r['title']!,
          'body': r['body']!,
          'mood_tag': r['mood_tag']!,
          'category': r['category']!,
          'intensity': r['intensity']!,
          'court_name': r['court_name'],
          'image_path': null,
          'is_anonymous': r['is_anonymous']!,
          'status': r['status']!,
          'flagged_off_topic': r['flagged_off_topic']!,
          'removal_reason': r['removal_reason'],
          'created_at': (r['created_at'] as DateTime).toIso8601String(),
          'updated_at': (r['created_at'] as DateTime).toIso8601String(),
        });
      }

      // ==========================================
      // 4. SEED COMMENTS & REPLIES
      // ==========================================
      final commentsSeed = [
        // Rant 001 comments
        {
          'id': 'cmt_001',
          'rant_id': 'rant_001',
          'author_id': user5.id,
          'parent_comment_id': null,
          'body': 'I was on Court 3 and saw that ball! It caught at least an inch of the sideline paint. Complete robbery.',
          'status': 'visible',
          'created_at': now.subtract(const Duration(hours: 22)),
        },
        {
          'id': 'cmt_002',
          'rant_id': 'rant_001',
          'author_id': mod1User.id,
          'parent_comment_id': 'cmt_001',
          'body': 'Remember Rule 6.D: if you are not 100% sure the ball was out, the call MUST be in favor of the opponent.',
          'status': 'visible',
          'created_at': now.subtract(const Duration(hours: 20)),
        },
        {
          'id': 'cmt_003',
          'rant_id': 'rant_001',
          'author_id': user2.id,
          'parent_comment_id': null,
          'body': 'This is why I just drive the ball at their chest instead of hitting the sidelines. No line call needed!',
          'status': 'visible',
          'created_at': now.subtract(const Duration(hours: 18)),
        },
        // Rant 002 comments
        {
          'id': 'cmt_004',
          'rant_id': 'rant_002',
          'author_id': user1.id,
          'parent_comment_id': null,
          'body': 'Huge milestone! Hitting a clean Erne in tournament conditions is one of the best feelings in the game.',
          'status': 'visible',
          'created_at': now.subtract(const Duration(days: 1, hours: 22)),
        },
        {
          'id': 'cmt_005',
          'rant_id': 'rant_002',
          'author_id': user4.id,
          'parent_comment_id': 'cmt_004',
          'body': 'What is an Erne? Still learning the vocabulary!',
          'status': 'visible',
          'created_at': now.subtract(const Duration(days: 1, hours: 15)),
        },
        {
          'id': 'cmt_006',
          'rant_id': 'rant_002',
          'author_id': user1.id,
          'parent_comment_id': 'cmt_005',
          'body': 'Check the glossary tab! It is jumping outside the kitchen sideline to volley a ball legally before it bounces.',
          'status': 'visible',
          'created_at': now.subtract(const Duration(days: 1, hours: 12)),
        },
        // Rant 004 comments
        {
          'id': 'cmt_007',
          'rant_id': 'rant_004',
          'author_id': mod2User.id,
          'parent_comment_id': null,
          'body': 'We are instituting random paddle testing for upcoming club league nights. Illegal grit will be barred.',
          'status': 'visible',
          'created_at': now.subtract(const Duration(days: 2, hours: 20)),
        },
        // Rant 021 comments
        {
          'id': 'cmt_008',
          'rant_id': 'rant_021',
          'author_id': user3.id,
          'parent_comment_id': null,
          'body': 'Wear polarized sunglasses and adjust your court positioning. Lobs are a standard pickleball shot.',
          'status': 'visible',
          'created_at': now.subtract(const Duration(hours: 8)),
        },
      ];

      for (final c in commentsSeed) {
        await txn.insert('comments', {
          'id': c['id']!,
          'rant_id': c['rant_id']!,
          'author_id': c['author_id']!,
          'parent_comment_id': c['parent_comment_id'],
          'body': c['body']!,
          'status': c['status']!,
          'created_at': (c['created_at'] as DateTime).toIso8601String(),
        });
      }

      // ==========================================
      // 5. SEED REACTIONS
      // ==========================================
      final reactionsSeed = [
        {'rant_id': 'rant_001', 'user_id': user5.id, 'type': 'same'},
        {'rant_id': 'rant_001', 'user_id': user2.id, 'type': 'pickle_power'},
        {'rant_id': 'rant_001', 'user_id': mod1User.id, 'type': 'paddle_down'},
        {'rant_id': 'rant_001', 'user_id': adminUser.id, 'type': 'same'},
        {'rant_id': 'rant_002', 'user_id': user1.id, 'type': 'pickle_power'},
        {'rant_id': 'rant_002', 'user_id': user5.id, 'type': 'pickle_power'},
        {'rant_id': 'rant_002', 'user_id': adminUser.id, 'type': 'pickle_power'},
        {'rant_id': 'rant_003', 'user_id': user1.id, 'type': 'haha'},
        {'rant_id': 'rant_003', 'user_id': user5.id, 'type': 'haha'},
        {'rant_id': 'rant_003', 'user_id': mod2User.id, 'type': 'haha'},
        {'rant_id': 'rant_004', 'user_id': mod1User.id, 'type': 'same'},
        {'rant_id': 'rant_004', 'user_id': user1.id, 'type': 'same'},
        {'rant_id': 'rant_004', 'user_id': user2.id, 'type': 'paddle_down'},
        {'rant_id': 'rant_007', 'user_id': user2.id, 'type': 'same'},
        {'rant_id': 'rant_008', 'user_id': adminUser.id, 'type': 'pickle_power'},
        {'rant_id': 'rant_010', 'user_id': mod1User.id, 'type': 'pickle_power'},
        {'rant_id': 'rant_021', 'user_id': user5.id, 'type': 'same'},
      ];

      for (final rx in reactionsSeed) {
        await txn.insert('reactions', {
          'id': _uuid.v4(),
          'rant_id': rx['rant_id']!,
          'user_id': rx['user_id']!,
          'type': rx['type']!,
          'created_at': now.subtract(const Duration(hours: 12)).toIso8601String(),
        });
      }

      // ==========================================
      // 6. SEED BOOKMARKS
      // ==========================================
      final bookmarksSeed = [
        {'user_id': user1.id, 'rant_id': 'rant_002'},
        {'user_id': user1.id, 'rant_id': 'rant_008'},
        {'user_id': user5.id, 'rant_id': 'rant_001'},
        {'user_id': user5.id, 'rant_id': 'rant_005'},
      ];

      for (final bm in bookmarksSeed) {
        await txn.insert('bookmarks', {
          'user_id': bm['user_id']!,
          'rant_id': bm['rant_id']!,
          'created_at': now.subtract(const Duration(hours: 10)).toIso8601String(),
        });
      }

      // ==========================================
      // 7. SEED REPORTS
      // ==========================================
      final reportsSeed = [
        {
          'id': 'rep_001',
          'reporter_id': user5.id,
          'target_type': 'rant',
          'target_id': 'rant_021',
          'reason': 'offensive',
          'note': 'Calling out players and accusing them of lack of honor.',
          'status': 'open',
          'created_at': now.subtract(const Duration(hours: 4)),
        },
        {
          'id': 'rep_002',
          'reporter_id': mod1User.id,
          'target_type': 'rant',
          'target_id': 'rant_017',
          'reason': 'off_topic',
          'note': 'Rant is about downtown taco trucks with zero pickleball content.',
          'status': 'open',
          'created_at': now.subtract(const Duration(hours: 7)),
        },
      ];

      for (final rep in reportsSeed) {
        await txn.insert('reports', {
          'id': rep['id']!,
          'reporter_id': rep['reporter_id']!,
          'target_type': rep['target_type']!,
          'target_id': rep['target_id']!,
          'reason': rep['reason']!,
          'note': rep['note'],
          'status': rep['status']!,
          'created_at': (rep['created_at'] as DateTime).toIso8601String(),
        });
      }

      // ==========================================
      // 8. SEED MODERATION LOGS
      // ==========================================
      final logsSeed = [
        {
          'id': 'log_001',
          'moderator_id': mod1User.id,
          'action': 'remove',
          'target_user_id': user3.id,
          'target_type': 'rant',
          'target_id': 'rant_019',
          'reason': 'Targeted harassment of tournament official.',
          'created_at': now.subtract(const Duration(days: 12)),
        },
        {
          'id': 'log_002',
          'moderator_id': mod1User.id,
          'action': 'strike',
          'target_user_id': user3.id,
          'target_type': 'user',
          'target_id': user3.id,
          'reason': 'Strike 3 issued: automatic 7-day court suspension.',
          'created_at': now.subtract(const Duration(days: 12)),
        },
        {
          'id': 'log_003',
          'moderator_id': mod2User.id,
          'action': 'remove',
          'target_user_id': user2.id,
          'target_type': 'rant',
          'target_id': 'rant_020',
          'reason': 'Commercial bot crypto spam.',
          'created_at': now.subtract(const Duration(days: 15)),
        },
        {
          'id': 'log_004',
          'moderator_id': mod2User.id,
          'action': 'strike',
          'target_user_id': user2.id,
          'target_type': 'user',
          'target_id': user2.id,
          'reason': 'Strike 2 issued: final warning before suspension.',
          'created_at': now.subtract(const Duration(days: 15)),
        },
      ];

      for (final log in logsSeed) {
        await txn.insert('moderation_logs', {
          'id': log['id']!,
          'moderator_id': log['moderator_id']!,
          'action': log['action']!,
          'target_user_id': log['target_user_id']!,
          'target_type': log['target_type'],
          'target_id': log['target_id'],
          'reason': log['reason'],
          'created_at': (log['created_at'] as DateTime).toIso8601String(),
        });
      }

      // ==========================================
      // 9. SEED NOTIFICATIONS
      // ==========================================
      final notificationsSeed = [
        {
          'id': 'notif_001',
          'user_id': user2.id,
          'type': 'warning',
          'message': 'FINAL WARNING: You received strike 2 for spamming commercial offers. A 3rd strike will trigger a 7-day suspension.',
          'related_rant_id': 'rant_020',
          'is_read': 0,
          'created_at': now.subtract(const Duration(days: 15)),
        },
        {
          'id': 'notif_002',
          'user_id': user3.id,
          'type': 'suspension',
          'message': 'Your account has been suspended for 7 days due to receiving 3 strikes (Harassment of referee).',
          'related_rant_id': 'rant_019',
          'is_read': 0,
          'created_at': now.subtract(const Duration(days: 12)),
        },
        {
          'id': 'notif_003',
          'user_id': user1.id,
          'type': 'reaction',
          'message': 'court_judge gave your rant "The Phantom Line Call" a reaction!',
          'related_rant_id': 'rant_001',
          'is_read': 1,
          'created_at': now.subtract(const Duration(hours: 12)),
        },
        {
          'id': 'notif_004',
          'user_id': user1.id,
          'type': 'comment',
          'message': 'volley_val commented on your rant: "I was on Court 3 and saw that ball!"',
          'related_rant_id': 'rant_001',
          'is_read': 0,
          'created_at': now.subtract(const Duration(hours: 22)),
        },
        {
          'id': 'notif_005',
          'user_id': user4.id,
          'type': 'warning',
          'message': 'Welcome to Picklerant! Your first 3 rants will be reviewed by court moderators before appearing publicly.',
          'related_rant_id': 'rant_016',
          'is_read': 0,
          'created_at': now.subtract(const Duration(hours: 5)),
        },
      ];

      for (final n in notificationsSeed) {
        await txn.insert('notifications', {
          'id': n['id']!,
          'user_id': n['user_id']!,
          'type': n['type']!,
          'message': n['message']!,
          'related_rant_id': n['related_rant_id'],
          'is_read': n['is_read']!,
          'created_at': (n['created_at'] as DateTime).toIso8601String(),
        });
      }
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyIsSeeded, true);
  }
}
