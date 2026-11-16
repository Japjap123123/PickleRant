import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
import '../data/models/models.dart';
import '../data/repositories/repositories.dart';
import 'keyword_filter_service.dart';
import 'notification_service.dart';

class SuspendedUserException implements Exception {
  final String message;
  const SuspendedUserException([
    this.message = 'Your account is suspended. You may read rants, but cannot post, comment, or react.',
  ]);

  @override
  String toString() => message;
}

class RantSubmissionResult {
  final RantModel rant;
  final bool isLive;
  final String reason;

  const RantSubmissionResult({
    required this.rant,
    required this.isLive,
    required this.reason,
  });
}

class RantService {
  final RantRepository _rantRepository;
  final UserRepository _userRepository;
  final ReactionRepository _reactionRepository;
  final CommentRepository _commentRepository;
  final BookmarkRepository _bookmarkRepository;
  final KeywordFilterService _keywordFilterService;
  final NotificationService _notificationService;
  final Uuid _uuid = const Uuid();

  RantService({
    RantRepository? rantRepository,
    UserRepository? userRepository,
    ReactionRepository? reactionRepository,
    CommentRepository? commentRepository,
    BookmarkRepository? bookmarkRepository,
    KeywordFilterService? keywordFilterService,
    NotificationService? notificationService,
  })  : _rantRepository = rantRepository ?? SqliteRantRepository(),
        _userRepository = userRepository ?? SqliteUserRepository(),
        _reactionRepository = reactionRepository ?? SqliteReactionRepository(),
        _commentRepository = commentRepository ?? SqliteCommentRepository(),
        _bookmarkRepository = bookmarkRepository ?? SqliteBookmarkRepository(),
        _keywordFilterService = keywordFilterService ?? const KeywordFilterService(),
        _notificationService = notificationService ?? NotificationService();

  /// Creates a rant enforcing keyword check and new-user trust rules.
  Future<RantSubmissionResult> createRant({
    required UserModel author,
    required String title,
    required String body,
    required MoodTag moodTag,
    required RantCategory category,
    required int intensity,
    String? courtName,
    String? imagePath,
    bool isAnonymous = false,
  }) async {
    // 1. Suspension check
    if (author.isSuspended) {
      throw const SuspendedUserException();
    }

    // 2. Length limits
    final cleanTitle = title.trim();
    final cleanBody = body.trim();
    if (cleanTitle.isEmpty || cleanBody.isEmpty) {
      throw ArgumentError('Title and rant body cannot be empty.');
    }
    if (cleanTitle.length > AppConstants.maxTitleLength) {
      throw ArgumentError('Title cannot exceed ${AppConstants.maxTitleLength} characters.');
    }
    if (cleanBody.length > AppConstants.maxBodyLength) {
      throw ArgumentError('Body cannot exceed ${AppConstants.maxBodyLength} characters.');
    }

    // 3. Keyword check
    final analysis = _keywordFilterService.analyze(cleanTitle, cleanBody);

    bool flaggedOffTopic = false;
    RantStatus status;
    String submissionMessage;

    if (!analysis.isLikelyPickleball) {
      // Rule: No pickleball keywords found -> flagged off-topic & forced pending
      flaggedOffTopic = true;
      status = RantStatus.pending;
      submissionMessage = 'No pickleball keywords detected. Your rant was sent to the moderation queue for off-topic review.';
    } else if (analysis.hasBannedWords) {
      // Rule: Prohibited words found -> flagged & forced pending
      flaggedOffTopic = true;
      status = RantStatus.pending;
      submissionMessage = 'Content flagged for sensitive language. Pending moderator review.';
    } else if (!author.meetsTrustThreshold) {
      // Rule: New-user trust rule: pending until 3 approved rants
      status = RantStatus.pending;
      submissionMessage = 'New player trust rule: Your first 3 rants are reviewed by court moderators (${author.approvedRantCount}/3 approved so far).';
    } else {
      // Rule: Trusted user + on-topic pickleball -> instantly approved and live!
      status = RantStatus.approved;
      submissionMessage = 'Your rant is LIVE on the courts! Serve it up.';
    }

    final rantId = _uuid.v4();
    final now = DateTime.now();

    final rant = RantModel(
      id: rantId,
      authorId: author.id,
      title: cleanTitle,
      body: cleanBody,
      moodTag: moodTag,
      category: category,
      intensity: intensity.clamp(1, 5),
      courtName: courtName?.trim().isNotEmpty == true ? courtName!.trim() : null,
      imagePath: imagePath,
      isAnonymous: isAnonymous,
      status: status,
      flaggedOffTopic: flaggedOffTopic,
      createdAt: now,
      updatedAt: now,
      authorUsername: isAnonymous ? 'Anonymous Dinker' : author.username,
      authorRole: isAnonymous ? null : author.role,
    );

    await _rantRepository.createRant(rant);

    // If instantly approved, increment author's approved count
    if (status == RantStatus.approved) {
      await _userRepository.incrementApprovedRants(author.id);
    } else {
      // Notify author that rant is pending review
      await _notificationService.notifyStrike(
        userId: author.id,
        strikeCount: 0,
        reason: 'Rant "$cleanTitle" submitted and pending review.',
      );
    }

    return RantSubmissionResult(
      rant: rant,
      isLive: status == RantStatus.approved,
      reason: submissionMessage,
    );
  }

  /// Edits an existing rant.
  Future<void> editRant({
    required String rantId,
    required UserModel currentUser,
    required String title,
    required String body,
    required MoodTag moodTag,
    required RantCategory category,
    required int intensity,
    String? courtName,
    String? imagePath,
    bool isAnonymous = false,
  }) async {
    if (currentUser.isSuspended) {
      throw const SuspendedUserException();
    }

    final existing = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (existing == null) {
      throw ArgumentError('Rant not found.');
    }

    // Permission check: only author or mod/admin can edit
    if (existing.authorId != currentUser.id && !currentUser.isModerator) {
      throw StateError('You do not have permission to edit this rant.');
    }

    final updated = existing.copyWith(
      title: title.trim(),
      body: body.trim(),
      moodTag: moodTag,
      category: category,
      intensity: intensity.clamp(1, 5),
      courtName: courtName?.trim().isNotEmpty == true ? courtName!.trim() : null,
      imagePath: imagePath,
      isAnonymous: isAnonymous,
      updatedAt: DateTime.now(),
    );

    await _rantRepository.updateRant(updated);
  }

  /// Deletes a rant.
  Future<void> deleteRant(String rantId, UserModel currentUser) async {
    final existing = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (existing == null) return;

    if (existing.authorId != currentUser.id && !currentUser.isModerator) {
      throw StateError('You do not have permission to delete this rant.');
    }

    await _rantRepository.deleteRant(rantId);
  }

  /// Gets paginated feed.
  Future<List<RantModel>> getFeed({
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    RantSort sort = RantSort.newest,
    int limit = 10,
    int offset = 0,
    bool showRealAuthor = false,
  }) async {
    return await _rantRepository.getFeed(
      currentUserId: currentUserId,
      mood: mood,
      category: category,
      sort: sort,
      limit: limit,
      offset: offset,
      showRealAuthor: showRealAuthor,
    );
  }

  /// Gets single rant details with author visibility logic.
  Future<RantModel?> getRantDetails(String rantId, {String? currentUserId, bool isModerator = false}) async {
    return await _rantRepository.getRantById(
      rantId,
      currentUserId: currentUserId,
      showRealAuthor: isModerator,
    );
  }

  /// Gets Rant of the Week for hero banner.
  Future<RantModel?> getRantOfTheWeek({String? currentUserId, bool showRealAuthor = false}) async {
    return await _rantRepository.getRantOfTheWeek(
      currentUserId: currentUserId,
      showRealAuthor: showRealAuthor,
    );
  }

  /// Searches rants.
  Future<List<RantModel>> searchRants({
    required String query,
    String? currentUserId,
    MoodTag? mood,
    RantCategory? category,
    String? courtName,
    int? minIntensity,
    int? maxIntensity,
    int limit = 20,
    int offset = 0,
    bool showRealAuthor = false,
  }) async {
    return await _rantRepository.searchRants(
      query: query,
      currentUserId: currentUserId,
      mood: mood,
      category: category,
      courtName: courtName,
      minIntensity: minIntensity,
      maxIntensity: maxIntensity,
      limit: limit,
      offset: offset,
      showRealAuthor: showRealAuthor,
    );
  }

  /// Toggles reaction on a rant.
  Future<ReactionType?> toggleReaction({
    required String rantId,
    required UserModel currentUser,
    required ReactionType type,
  }) async {
    if (currentUser.isSuspended) {
      throw const SuspendedUserException();
    }

    final newReaction = await _reactionRepository.toggleReaction(rantId, currentUser.id, type);

    // If reaction was added (not removed) and user is not author, notify author
    if (newReaction != null) {
      final rant = await _rantRepository.getRantById(rantId, showRealAuthor: true);
      if (rant != null && rant.authorId != currentUser.id) {
        await _notificationService.notifyReaction(
          rantAuthorId: rant.authorId,
          reactorUsername: currentUser.username,
          rantId: rant.id,
          rantTitle: rant.title,
          reactionType: newReaction,
        );
      }
    }

    return newReaction;
  }

  /// Adds a comment or reply to a rant.
  Future<CommentModel> addComment({
    required String rantId,
    required UserModel currentUser,
    required String body,
    String? parentCommentId,
  }) async {
    if (currentUser.isSuspended) {
      throw const SuspendedUserException();
    }

    final cleanBody = body.trim();
    if (cleanBody.isEmpty) {
      throw ArgumentError('Comment cannot be empty.');
    }

    final comment = CommentModel(
      id: _uuid.v4(),
      rantId: rantId,
      authorId: currentUser.id,
      parentCommentId: parentCommentId,
      body: cleanBody,
      status: CommentStatus.visible,
      createdAt: DateTime.now(),
      authorUsername: currentUser.username,
      authorRole: currentUser.role,
    );

    await _commentRepository.createComment(comment);

    // Trigger notification
    final rant = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (rant != null) {
      if (parentCommentId != null) {
        final parentComment = await _commentRepository.getCommentById(parentCommentId);
        if (parentComment != null && parentComment.authorId != currentUser.id) {
          await _notificationService.notifyReply(
            parentAuthorId: parentComment.authorId,
            replierUsername: currentUser.username,
            rantId: rantId,
            replySnippet: cleanBody.length > 50 ? '${cleanBody.substring(0, 50)}...' : cleanBody,
          );
        }
      } else {
        if (rant.authorId != currentUser.id) {
          await _notificationService.notifyComment(
            rantAuthorId: rant.authorId,
            commenterUsername: currentUser.username,
            rantId: rant.id,
            rantTitle: rant.title,
            commentSnippet: cleanBody.length > 50 ? '${cleanBody.substring(0, 50)}...' : cleanBody,
          );
        }
      }
    }

    return comment;
  }

  /// Gets threaded comments for a rant.
  Future<List<CommentModel>> getComments(String rantId) async {
    return await _commentRepository.getCommentsByRantId(rantId);
  }

  /// Toggles bookmark.
  Future<bool> toggleBookmark(String userId, String rantId) async {
    return await _bookmarkRepository.toggleBookmark(userId, rantId);
  }

  /// Gets saved rants.
  Future<List<RantModel>> getSavedRants(String userId) async {
    return await _rantRepository.getSavedRants(userId);
  }

  /// Gets court leaderboard.
  Future<List<Map<String, dynamic>>> getCourtLeaderboard() async {
    return await _rantRepository.getCourtLeaderboard();
  }
}
