class AppConstants {
  AppConstants._();

  static const String appName = 'Picklerant';
  static const String appTagline = 'Where pickleball players serve heat and call out kitchen fouls.';

  // Storage Keys
  static const String keyThemeMode = 'picklerant_theme_mode';
  static const String keyUserId = 'picklerant_logged_user_id';
  static const String keyHasSeenOnboarding = 'picklerant_seen_onboarding';

  // Rules & Limits
  static const int minApprovedRantsForInstantPost = 3;
  static const int maxStrikesBeforeSuspension = 3;
  static const int suspensionDays = 7;
  static const int maxTitleLength = 80;
  static const int maxBodyLength = 1000;
  static const int feedPageSize = 10;

  // Humor Microcopy
  static const String emptyFeedText = 'No rants yet. The courts are quiet.';
  static const String emptyFeedSubtext = 'Be the first to step into the kitchen and drop a hot take!';
  static const String emptyBookmarksText = 'No bookmarked rants yet.';
  static const String emptyBookmarksSubtext = 'Save spicy rants here to read again during court changeovers.';
  static const String emptyNotificationsText = 'All quiet on the sidelines.';
  static const String emptyNotificationsSubtext = 'No new notifications right now. Get back out there and play!';
  static const String emptySearchText = 'No rants found matching your search.';
  static const String emptySearchSubtext = 'Try checking different keywords, moods, or court names.';
  static const String emptyPendingText = 'Pending queue is clean!';
  static const String emptyPendingSubtext = 'All rants have been reviewed. Great work keeping the courts in check.';
  static const String emptyReportsText = 'Zero open disputes.';
  static const String emptyReportsSubtext = 'No active line call or kitchen violations reported.';

  // Pickleball Keywords for on-topic check
  static const List<String> pickleballKeywords = [
    'pickleball',
    'paddle',
    'dink',
    'kitchen',
    'serve',
    'court',
    'rally',
    'erne',
    'banger',
    'volley',
    'lob',
    'net',
    'baseline',
    'third shot',
    'drop',
    'atp',
    'stacking',
    'tournament',
    'dupr',
    'line call',
    'pickle',
  ];

  // Banned / offensive words list
  static const List<String> bannedKeywords = [
    'hate',
    'scam',
    'cheat',
    'slur',
    'kill',
    'violence',
    'racist',
  ];

  // Intensity labels
  static const Map<int, String> intensityLabels = {
    1: 'Mild Annoyance',
    2: 'Simmering Frustration',
    3: 'Kitchen Drama',
    4: 'Heated Volley',
    5: 'Paddle-Throwing Rage',
  };

  // Mood tags
  static const List<String> moodTags = [
    'Victory',
    'Salty',
    'Funny',
    'Drama',
    'Gear',
    'Question',
  ];

  // Categories
  static const List<String> categories = [
    'Bad Calls',
    'Line Disputes',
    'Kitchen Violations',
    'Paddle Drama',
    'Partner Problems',
    'Court Conditions',
    'Tournament Stories',
    'Good Vibes',
  ];

  // Skill levels
  static const List<String> skillLevels = [
    'Beginner',
    'Intermediate',
    'Advanced',
    'Pro',
  ];

  // Reaction types
  static const String reactionPicklePower = 'pickle_power';
  static const String reactionSame = 'same';
  static const String reactionHaha = 'haha';
  static const String reactionPaddleDown = 'paddle_down';

  // User roles
  static const String roleUser = 'user';
  static const String roleModerator = 'moderator';
  static const String roleAdmin = 'admin';

  // User statuses
  static const String statusActive = 'active';
  static const String statusSuspended = 'suspended';
  static const String statusBanned = 'banned';

  // Rant statuses
  static const String rantPending = 'pending';
  static const String rantApproved = 'approved';
  static const String rantRemoved = 'removed';
}
