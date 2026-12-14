import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'crash_reporting.dart';
import '../models/models.dart';

/// Keeps a guest's chat history readable after they register, and the name
/// on someone's posts current after they change it.
///
/// Linking a credential preserves the Firebase uid, so ownership of past
/// messages never moves. What linking cannot fix is the denormalized author
/// name stored on each message document: without this rewrite, a new
/// registrant's old messages keep reading "Guest 4f2a".
class ChatHistoryService {
  final FirebaseFirestore _db;

  ChatHistoryService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  /// Firestore rejects batches larger than 500 writes.
  static const int _batchSize = 400;

  /// Counts the messages and comments written by [userId].
  ///
  /// Returns null when the count cannot be taken, so callers can stay quiet
  /// rather than promising to save history they could not see.
  Future<int?> countAuthoredMessages(String userId) async {
    try {
      final snapshot = await _authoredBy(userId).count().get();
      return snapshot.count;
    } catch (e, stack) {
      CrashReporting.recordError(
        e,
        stack,
        reason: 'ChatHistoryService.countAuthoredMessages failed',
      );
      return null;
    }
  }

  /// Rewrites the stored author fields on everything [profile] has written
  /// and every photo they have posted.
  ///
  /// Returns the number of documents rewritten, or null if the rewrite could
  /// not run — a missing collection-group index or a rules denial must never
  /// block registration, or undo a name change, which have already succeeded
  /// by this point.
  Future<int?> renameAuthor(UserProfile profile) async {
    try {
      final written = await _authoredBy(profile.id).get();
      final posted = await _db
          .collection('photos')
          .where('userId', isEqualTo: profile.id)
          .get();
      final docs = [...written.docs, ...posted.docs];
      if (docs.isEmpty) return 0;

      for (var start = 0; start < docs.length; start += _batchSize) {
        final end = min(start + _batchSize, docs.length);
        final batch = _db.batch();
        for (final doc in docs.sublist(start, end)) {
          batch.update(doc.reference, {
            'userName': profile.name,
            'userInitials': profile.initials,
            'userAvatarColor': profile.avatarColor.toARGB32(),
          });
        }
        await batch.commit();
      }
      return docs.length;
    } catch (e, stack) {
      CrashReporting.recordError(
        e,
        stack,
        reason: 'ChatHistoryService.renameAuthor failed',
      );
      return null;
    }
  }

  /// Location chat lives at chats/{id}/messages and picture comments at
  /// comments/{id}/messages, so one collection-group query covers both.
  Query<Map<String, dynamic>> _authoredBy(String userId) =>
      _db.collectionGroup('messages').where('userId', isEqualTo: userId);
}
