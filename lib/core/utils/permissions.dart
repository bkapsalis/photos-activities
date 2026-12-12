import 'package:firebase_auth/firebase_auth.dart';

/// Moderators: may edit or delete anyone's photos and comments and bulk-delete
/// a location tab.
///
/// Mirrors the list in firestore.rules and storage.rules, which are what
/// actually enforce it, and in functions/src/config.ts, which decides who
/// may use the AI. The app checks only so it never offers an action the
/// server will refuse; keep all four lists in sync.
const adminEmails = {'bkapsalis@gmail.com', 'billpics234@gmail.com'};

/// True for a moderator. Like the rules, it requires the email to be
/// verified: Google sign-in verifies it, while a password account someone
/// registers with the same address does not.
bool isAdmin([User? user]) {
  user ??= FirebaseAuth.instance.currentUser;
  final email = user?.email?.toLowerCase();
  return user != null &&
      user.emailVerified &&
      email != null &&
      adminEmails.contains(email);
}

/// Whether the signed-in user may edit or delete something owned by
/// [ownerId]: its owner, or a moderator.
bool canModify(String ownerId, [User? user]) {
  user ??= FirebaseAuth.instance.currentUser;
  if (user == null) return false;
  return (ownerId.isNotEmpty && user.uid == ownerId) || isAdmin(user);
}

/// Whether to offer the signed-in user uploading: always to a moderator,
/// and to everyone once config/app sets uploadsOpen. firestore.rules and
/// storage.rules enforce the same, so this only keeps the app from offering
/// an upload the server would refuse.
bool canUpload({required bool uploadsOpen, User? user}) =>
    uploadsOpen || isAdmin(user);
