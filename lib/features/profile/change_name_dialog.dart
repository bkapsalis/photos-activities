import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/chat_history_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/permissions.dart';

/// Names that would pass for the moderator or for the AI's notes, kept for
/// them. Keep in sync with reservedName in firestore.rules.
const reservedNames = {'bill kapsalis', 'ai naturalist', 'moderator', 'admin'};

const maxNameLength = 40;

/// [name] as it is saved: trimmed, with single spaces.
String tidyName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// What is wrong with [name] as the name on someone's posts, or null if
/// nothing. A [moderator] may use a reserved name: it is theirs.
String? nameProblem(String name, {required bool moderator}) {
  final tidy = tidyName(name);
  if (tidy.isEmpty) return 'Enter a name.';
  if (tidy.length > maxNameLength) {
    return 'Use $maxNameLength characters or fewer.';
  }
  final lower = tidy.toLowerCase();
  // "Guest 4f2a" is what the app calls someone not signed up.
  if (!moderator &&
      (reservedNames.contains(lower) || lower.startsWith('guest '))) {
    return 'That name is kept for someone else. Please choose another.';
  }
  return null;
}

/// "Your name": the name shown on the reader's comments, chat messages and
/// photos. Google and Apple start them on their account's name, or the part
/// of their email before the @, which a tester pointed out shows everyone
/// part of their address.
class ChangeNameDialog extends StatefulWidget {
  final String current;
  final bool moderator;

  /// Saves the new name. Returns why it did not, or null once it has.
  final Future<String?> Function(String name) save;

  const ChangeNameDialog({
    super.key,
    required this.current,
    required this.moderator,
    required this.save,
  });

  /// Asks the signed-in person for a new name and saves it, on the account
  /// and on everything they have posted. The new name, or null if unchanged.
  static Future<String?> show(BuildContext context, auth.User user) {
    return showDialog<String>(
      context: context,
      builder: (_) => ChangeNameDialog(
        current: UserProfile.fromFirebaseUser(user).name,
        moderator: isAdmin(user),
        save: _save,
      ),
    );
  }

  static Future<String?> _save(String name) async {
    final problem = await AuthService().changeName(name);
    if (problem != null) return problem;
    final user = auth.FirebaseAuth.instance.currentUser;
    // Best effort, as after registering: the account has the new name, and
    // a post this misses keeps the old one.
    if (user != null) {
      await ChatHistoryService().renameAuthor(
        UserProfile.fromFirebaseUser(user),
      );
    }
    return null;
  }

  @override
  State<ChangeNameDialog> createState() => _ChangeNameDialogState();
}

class _ChangeNameDialogState extends State<ChangeNameDialog> {
  late final _name = TextEditingController(text: widget.current);
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = tidyName(_name.text);
    final problem = nameProblem(name, moderator: widget.moderator);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    if (name == widget.current) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final failed = await widget.save(name);
    if (!mounted) return;
    if (failed != null) {
      setState(() {
        _saving = false;
        _error = failed;
      });
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Your name'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Shown on your comments, chat messages and photos, including '
            'the ones you have already posted. Your email stays private.',
            style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _name,
            autofocus: true,
            enabled: !_saving,
            maxLength: maxNameLength,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Name',
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
