enum UserRole {
  user,
  moderator,
  admin;

  String toMap() => name;
  static UserRole fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'moderator':
        return UserRole.moderator;
      case 'admin':
        return UserRole.admin;
      default:
        return UserRole.user;
    }
  }
}

enum UserStatus {
  active,
  suspended,
  banned;

  String toMap() => name;
  static UserStatus fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'suspended':
        return UserStatus.suspended;
      case 'banned':
        return UserStatus.banned;
      default:
        return UserStatus.active;
    }
  }
}

enum MoodTag {
  victory('Victory'),
  salty('Salty'),
  funny('Funny'),
  drama('Drama'),
  gear('Gear'),
  question('Question');

  final String label;
  const MoodTag(this.label);

  String toMap() => label;
  static MoodTag fromMap(String? val) {
    return MoodTag.values.firstWhere(
      (m) => m.label.toLowerCase() == val?.toLowerCase(),
      orElse: () => MoodTag.salty,
    );
  }
}

enum RantCategory {
  badCalls('Bad Calls'),
  lineDisputes('Line Disputes'),
  kitchenViolations('Kitchen Violations'),
  paddleDrama('Paddle Drama'),
  partnerProblems('Partner Problems'),
  courtConditions('Court Conditions'),
  tournamentStories('Tournament Stories'),
  goodVibes('Good Vibes');

  final String label;
  const RantCategory(this.label);

  String toMap() => label;
  static RantCategory fromMap(String? val) {
    return RantCategory.values.firstWhere(
      (c) => c.label.toLowerCase() == val?.toLowerCase(),
      orElse: () => RantCategory.lineDisputes,
    );
  }
}

enum SkillLevel {
  beginner('Beginner'),
  intermediate('Intermediate'),
  advanced('Advanced'),
  pro('Pro');

  final String label;
  const SkillLevel(this.label);

  String toMap() => label;
  static SkillLevel fromMap(String? val) {
    return SkillLevel.values.firstWhere(
      (s) => s.label.toLowerCase() == val?.toLowerCase(),
      orElse: () => SkillLevel.intermediate,
    );
  }
}

enum RantStatus {
  pending,
  approved,
  removed;

  String toMap() => name;
  static RantStatus fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'approved':
        return RantStatus.approved;
      case 'removed':
        return RantStatus.removed;
      default:
        return RantStatus.pending;
    }
  }
}

enum CommentStatus {
  visible,
  removed;

  String toMap() => name;
  static CommentStatus fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'removed':
        return CommentStatus.removed;
      default:
        return CommentStatus.visible;
    }
  }
}

enum ReactionType {
  picklePower('pickle_power'),
  same('same'),
  haha('haha'),
  paddleDown('paddle_down');

  final String value;
  const ReactionType(this.value);

  String toMap() => value;
  static ReactionType fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'same':
        return ReactionType.same;
      case 'haha':
        return ReactionType.haha;
      case 'paddle_down':
        return ReactionType.paddleDown;
      default:
        return ReactionType.picklePower;
    }
  }
}

enum ReportTargetType {
  rant,
  comment;

  String toMap() => name;
  static ReportTargetType fromMap(String? val) {
    return val?.toLowerCase() == 'comment'
        ? ReportTargetType.comment
        : ReportTargetType.rant;
  }
}

enum ReportReason {
  offTopic('off_topic'),
  offensive('offensive'),
  spam('spam'),
  other('other');

  final String value;
  const ReportReason(this.value);

  String toMap() => value;
  static ReportReason fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'offensive':
        return ReportReason.offensive;
      case 'spam':
        return ReportReason.spam;
      case 'other':
        return ReportReason.other;
      default:
        return ReportReason.offTopic;
    }
  }

  String get label {
    switch (this) {
      case ReportReason.offTopic:
        return 'Off-Topic (Not Pickleball)';
      case ReportReason.offensive:
        return 'Offensive / Disrespectful';
      case ReportReason.spam:
        return 'Spam or Advertising';
      case ReportReason.other:
        return 'Other Violation';
    }
  }
}

enum ReportStatus {
  open,
  resolved,
  dismissed;

  String toMap() => name;
  static ReportStatus fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'resolved':
        return ReportStatus.resolved;
      case 'dismissed':
        return ReportStatus.dismissed;
      default:
        return ReportStatus.open;
    }
  }
}

enum NotificationType {
  strike,
  warning,
  suspension,
  rantApproved,
  rantRemoved,
  reaction,
  comment,
  reply,
  system;

  String toMap() => name;
  static NotificationType fromMap(String? val) {
    switch (val?.toLowerCase()) {
      case 'warning':
        return NotificationType.warning;
      case 'suspension':
        return NotificationType.suspension;
      case 'rantapproved':
      case 'rant_approved':
        return NotificationType.rantApproved;
      case 'rantremoved':
      case 'rant_removed':
        return NotificationType.rantRemoved;
      case 'reaction':
        return NotificationType.reaction;
      case 'comment':
        return NotificationType.comment;
      case 'reply':
        return NotificationType.reply;
      case 'system':
        return NotificationType.system;
      default:
        return NotificationType.strike;
    }
  }
}
