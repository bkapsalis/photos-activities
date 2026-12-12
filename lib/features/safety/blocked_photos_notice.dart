import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/firestore_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/live_data.dart';
import 'blocked_people_screen.dart';

/// What an empty feed says when the reader's own blocks emptied it: there
/// are photos here, all from people they blocked. Without it, someone who
/// blocked the only person posting saw an app with no photos and no reason.
/// [otherwise] when no blocked person's photo is here, there being none.
class BlockedPhotosNotice extends StatelessWidget {
  /// The feed's category and location tab; null for every one.
  final String? category;
  final String? location;

  final Widget otherwise;
  final double titleSize;

  /// The photos hidden only by the reader's blocks. Firestore's unless a
  /// test supplies its own.
  final Stream<List<PhotoPost>> Function()? photosFromBlocked;

  const BlockedPhotosNotice({
    super.key,
    this.category,
    this.location,
    required this.otherwise,
    this.titleSize = 16,
    this.photosFromBlocked,
  });

  bool _isHere(PhotoPost photo) {
    bool same(String a, String b) =>
        a.trim().toLowerCase() == b.trim().toLowerCase();
    return (category == null || same(photo.category, category!)) &&
        (location == null || same(photo.location.name, location!));
  }

  @override
  Widget build(BuildContext context) {
    return LiveData<List<PhotoPost>>(
      identity: (category, location),
      stream: photosFromBlocked ?? FirestoreService().streamPhotosFromBlocked,
      errorMessage: 'Blocked photos could not be checked.',
      // Only ever an explanation, so the plain message until it is known.
      loading: otherwise,
      errorBuilder: (_, _) => otherwise,
      builder: (context, hidden) {
        if (!hidden.any(_isHere)) return otherwise;
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.visibility_off_outlined,
                  size: 64,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Photos are hidden because you blocked someone',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: titleSize,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                // The list, rather than unblocking at once: it may be
                // several people, and it names whom.
                OutlinedButton.icon(
                  onPressed: () => BlockedPeopleScreen.show(context),
                  icon: const Icon(Icons.block, size: 18),
                  label: const Text('Unblock'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
