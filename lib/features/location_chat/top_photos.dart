import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/firestore_service.dart';
import '../../core/utils/explore_picks.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/live_data.dart';
import '../../core/widgets/shared_widgets.dart';
import '../picture_chat/picture_chat_screen.dart';

/// The best-liked photos taken at a location, side by side, at the top of
/// its chat: what the place looks like, a tap from the conversation about
/// it. Nothing at all when the reader can see no photo there, because there
/// is none yet or all are from people they blocked.
class LocationTopPhotos extends StatelessWidget {
  final String locationName;

  /// Bigger, and centred under the place's name: the browser's photo panel.
  final bool large;

  /// Every photo, without what the reader blocked or reported. Firestore's
  /// unless a test supplies its own.
  final Stream<List<PhotoPost>> Function()? photos;

  const LocationTopPhotos({
    super.key,
    required this.locationName,
    this.large = false,
    this.photos,
  });

  static const count = 3;

  @override
  Widget build(BuildContext context) {
    // The same query the feed already listens to, so this is answered from
    // what the app has loaded: no further Firestore reads.
    return LiveData<List<PhotoPost>>(
      identity: locationName,
      stream: photos ?? FirestoreService().streamAllPhotos,
      errorMessage: 'Photos could not be loaded.',
      // An extra above the chat, so nothing while it loads or if it cannot.
      loading: const SizedBox.shrink(),
      errorBuilder: (_, _) => const SizedBox.shrink(),
      builder: (context, all) {
        final top = all.topLikedAt(locationName, count: count);
        if (top.isEmpty) return const SizedBox.shrink();
        final gap = large ? 12.0 : 8.0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: large
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text(
              'Most liked photos',
              style: TextStyle(
                fontSize: large ? 16 : 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: gap),
            // Three places, filled from the left, so one or two photos keep
            // the same size as three.
            Row(
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  Expanded(
                    child: i < top.length
                        ? _TopPhoto(photo: top[i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

/// One square photo with its likes; a tap opens it with its comments.
class _TopPhoto extends StatelessWidget {
  final PhotoPost photo;

  const _TopPhoto({required this.photo});

  void _open(BuildContext context) {
    AnalyticsService.photoViewed(photo.id);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PictureChatScreen(photoId: photo.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final decodeWidth =
              (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .round();
          return ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AppNetworkImage(
                  photo.imageUrl,
                  fit: BoxFit.cover,
                  decodeWidth: decodeWidth,
                ),
                if (photo.heartCount > 0)
                  Positioned(
                    left: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: HeartCount(count: photo.heartCount, iconSize: 12),
                    ),
                  ),
                // Over the photo, so the tap's ripple shows on it.
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: () => _open(context),
                      child: Semantics(
                        button: true,
                        label: 'Open a photo at ${photo.location.name}',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
