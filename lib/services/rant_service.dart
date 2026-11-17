import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
import '../data/models/models.dart';
import '../data/repositories/repositories.dart';
import 'keyword_filter_service.dart';
import 'notification_service.dart';

class SuspendedUserException implements Exception {
  final String message;
  const SuspendedUserException([
    this.message = 'Your account is currently suspended from posting, reacting, or commenting.',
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
  })  : _rantRepository = rantRepository ?? SupabaseRantRepository(),
        _userRepository = userRepository ?? SupabaseUserRepository(),
        _reactionRepository = reactionRepository ?? SupabaseReactionRepository(),
        _commentRepository = commentRepository ?? SupabaseCommentRepository(),
        _bookmarkRepository = bookmarkRepository ?? SupabaseBookmarkRepository(),
        _keywordFilterService = keywordFilterService ?? const KeywordFilterService(),
        _notificationService = notificationService ?? NotificationService();

  sb.SupabaseClient? get _supabaseClient {
    try {
      return sb.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  bool get _useSupabaseRpc =>
      _rantRepository is SupabaseRantRepository && _supabaseClient != null;

  /// Creates a rant enforcing keyword check and new-user trust rules on the server via `create_rant` RPC.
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
    if (author.isSuspended || author.isBanned) {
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

    if (_useSupabaseRpc) {
      final res = await _supabaseClient!.rpc('create_rant', params: {
        'p_title': cleanTitle,
        'p_body': cleanBody,
        'p_mood_tag': moodTag.toMap(),
        'p_category': category.toMap(),
        'p_intensity': intensity.clamp(1, 5),
        'p_court_name': courtName?.trim().isNotEmpty == true ? courtName!.trim() : null,
        'p_image_url': imagePath,
        'p_is_anonymous': isAnonymous,
      });

      final data = Map<String, dynamic>.from(res as Map);
      final rantId = data['id'] as String;
      final statusStr = data['status'] as String? ?? 'pending';
      final status = RantStatus.fromMap(statusStr);
      final isLive = data['is_live'] == true || status == RantStatus.approved;
      final flagged = data['flagged_off_topic'] == true;
      final reason = data['reason'] as String? ??
          (isLive
              ? 'Your rant is live on the court feed!'
              : 'Your rant was submitted for moderator review.');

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
        flaggedOffTopic: flagged,
        createdAt: now,
        updatedAt: now,
        authorUsername: isAnonymous ? 'Anonymous Dinker' : author.username,
        authorAvatarPath: isAnonymous ? null : author.avatarPath,
        authorRole: isAnonymous ? null : author.role,
      );

      return RantSubmissionResult(
        rant: rant,
        isLive: isLive,
        reason: reason,
      );
    }

    // Fallback for in-memory unit/integration tests
    final analysis = _keywordFilterService.analyze(cleanTitle, cleanBody);

    bool flaggedOffTopic = false;
    RantStatus status;
    String submissionMessage;

    if (!analysis.isLikelyPickleball) {
      flaggedOffTopic = true;
      status = RantStatus.pending;
      submissionMessage =
          'No pickleball keywords detected. Your rant was sent to the moderation queue for off-topic review.';
    } else if (analysis.hasBannedWords) {
      flaggedOffTopic = true;
      status = RantStatus.pending;
      submissionMessage =
          'Your rant contains words that require moderator review before appearing on the court feed.';
    } else if (!author.meetsTrustThreshold && !author.isModerator) {
      status = RantStatus.pending;
      submissionMessage =
          'New player rule: Your first ${AppConstants.minApprovedRantsForInstantPost} rants require moderator approval (${author.approvedRantCount}/${AppConstants.minApprovedRantsForInstantPost} approved so far).';
    } else {
      status = RantStatus.approved;
      submissionMessage = 'Your rant is live on the court feed!';
    }

    final now = DateTime.now();
    final rant = RantModel(
      id: _uuid.v4(),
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
      authorAvatarPath: isAnonymous ? null : author.avatarPath,
      authorRole: isAnonymous ? null : author.role,
    );

    await _rantRepository.createRant(rant);

    if (status == RantStatus.approved) {
      await _userRepository.incrementApprovedRants(author.id);
    } else {
      await _notificationService.notifyRantApproved(
        authorId: author.id,
        rantId: rant.id,
        rantTitle: '${rant.title} (Pending Review)',
      );
    }

    return RantSubmissionResult(
      rant: rant,
      isLive: status == RantStatus.approved,
      reason: submissionMessage,
    );
  }

  /// Updates an existing rant via `edit_rant` RPC.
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
    if (currentUser.isSuspended || currentUser.isBanned) {
      throw const SuspendedUserException();
    }

    if (_useSupabaseRpc) {
      await _supabaseClient!.rpc('edit_rant', params: {
        'p_rant_id': rantId,
        'p_title': title.trim(),
        'p_body': body.trim(),
        'p_mood_tag': moodTag.toMap(),
        'p_category': category.toMap(),
        'p_intensity': intensity.clamp(1, 5),
        'p_court_name': courtName?.trim().isNotEmpty == true ? courtName!.trim() : null,
        'p_image_url': imagePath,
        'p_is_anonymous': isAnonymous,
      });
      return;
    }

    final existing = await _rantRepository.getRantById(rantId, showRealAuthor: true);
    if (existing == null) {
      throw ArgumentError('Rant not found.');
    }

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
    if (_useSupabaseRpc) {
      await _rantRepository.deleteRant(rantId);
      return;
    }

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
    if (currentUser.isSuspended || currentUser.isBanned) {
      throw const SuspendedUserException();
    }

    final newReaction = await _reactionRepository.toggleReaction(rantId, currentUser.id, type);

    // On Supabase, `trg_notify_on_reaction` automatically creates the notification.
    if (!_useSupabaseRpc && newReaction != null) {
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
    if (currentUser.isSuspended || currentUser.isBanned) {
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
      authorAvatarPath: currentUser.avatarPath,
      authorRole: currentUser.role,
    );

    await _commentRepository.createComment(comment);

    // On Supabase, `trg_notify_on_comment` automatically creates the notification.
    if (!_useSupabaseRpc) {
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
