import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import '../../core/constants/constants.dart';
import '../../core/models/models.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/photo_deletion_service.dart';
import '../../core/services/safety_service.dart';
import '../../core/utils/permissions.dart';
import '../../core/utils/photo_labels.dart';
import '../../core/utils/user_action.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_network_image.dart';
import '../../core/widgets/like_button.dart';
import '../../core/widgets/live_data.dart';
import '../../core/widgets/shared_widgets.dart';
import '../chat/widgets/chat_widgets.dart';
import '../home/widgets/edit_photo_dialog.dart';
import '../home/widgets/full_screen_photo_view.dart';
import '../map/photo_location_screen.dart';
import '../safety/report_dialog.dart';
import 'ai_widgets.dart';

class PictureChatScreen extends StatelessWidget {
  final String photoId;
  final VoidCallback? onClose;

  const PictureChatScreen({super.key, required this.photoId, this.onClose});

  Widget _withBackButton(BuildContext context, String title, Widget body) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onClose ?? () => Navigator.pop(context),
        ),
        title: Text(title),
      ),
      body: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Live, so a like, an edit or a new comment count shows at once, here
    // and on the feed behind it.
    return LiveData<PhotoPost?>(
      identity: photoId,
      stream: () => FirestoreService().streamPhoto(photoId),
      errorMessage: 'This photo could not be loaded.',
      loading: const Scaffold(body: Center(child: CircularProgressIndicator())),
      errorBuilder: (context, retry) => _withBackButton(
        context,
        'Photo',
        LoadErrorView(
          message: 'This photo could not be loaded.',
          onRetry: retry,
        ),
      ),
      builder: (context, photo) {
        if (photo == null) {
          return _withBackButton(
            context,
            'Photo Not Found',
            const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.broken_image,
                    size: 64,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'This photo could not be found.',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'It may have been deleted.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) =>
              showsPhotoBesideChat(constraints.biggest, isWeb: kIsWeb)
              ? _WidePictureChat(
                  photo: photo,
                  onClose: onClose,
                  // In the app the screen is all its own; in a browser
                  // it floats over the page like any site's photo viewer.
                  fillScreen: !kIsWeb,
                )
              : _MobilePictureChat(photo: photo, onClose: onClose),
        );
      },
    );
  }
}

/// Posts [text] as a comment on [photoId] by the signed-in reader. Resolves
/// to whether it was posted; a failure has already been explained to them.
Future<bool> _addComment(
  BuildContext context,
  String photoId,
  String text,
) async {
  final currentUser = auth.FirebaseAuth.instance.currentUser;
  if (currentUser == null) {
    // A comment signed by a placeholder account would not belong to anyone,
    // so it could never be edited, deleted, or counted on a profile.
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Sign in to add a comment.')));
    return false;
  }
  final comment = Comment(
    id: '',
    user: UserProfile.fromFirebaseUser(currentUser),
    text: text,
    timestamp: 'Just now',
  );
  return runUserAction(
    context,
    () => FirestoreService().addComment(photoId, comment),
    failureMessage: 'Your comment was not posted. Please try again.',
    explain: explainBan,
  );
}

// ── Mobile: the photo, then its comments, as one scrolling page ──────

class _MobilePictureChat extends StatefulWidget {
  final PhotoPost photo;
  final VoidCallback? onClose;

  const _MobilePictureChat({required this.photo, this.onClose});

  @override
  State<_MobilePictureChat> createState() => _MobilePictureChatState();
}

class _MobilePictureChatState extends State<_MobilePictureChat> {
  final _scroll = ScrollController();
  final _aiNotes = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Posts a comment, then scrolls to the end of the page, where it appears.
  Future<bool> _send(String text) async {
    final posted = await _addComment(context, widget.photo.id, text);
    if (posted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
    return posted;
  }

  /// Brings the AI's notes into view: they sit under the photo, out of
  /// sight, and new ones arrive a moment after the AI answers, so they are
  /// looked for over a few seconds.
  Future<void> _showAiNotes() async {
    for (var tries = 0; tries < 30 && mounted; tries++) {
      final notes = _aiNotes.currentContext;
      if (notes != null && notes.mounted) {
        await Scrollable.ensureVisible(
          notes,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        return;
      }
      await Future.delayed(const Duration(milliseconds: 100));
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    final onClose = widget.onClose;
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    // A phone on its side: the photo down the left, the page beside it.
    final sideways = screen.width > screen.height;
    final photoPanel = Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        TapToEnlarge(
          photo: photo,
          child: AppNetworkImage(
            photo.imageUrl,
            fit: BoxFit.contain,
            // Shown on black: dark loading and error states.
            onDark: true,
          ),
        ),
        // Location pill, kept on the photo: a long one scrolls.
        Positioned(
          bottom: 12,
          left: 12,
          right: 12,
          child: Align(
            alignment: Alignment.centerLeft,
            child: LocationPill(locationName: photoLabel(photo)),
          ),
        ),
      ],
    );
    // Who posted the photo and the whole conversation scroll as one page,
    // under the photo or beside it, so a discussion is read by scrolling.
    // With them fixed, a tester could read only one comment at a time in the
    // strip left under the photo.
    final page = Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            child: Column(
              children: [
                // As tall as the photo is at full width, so it is never
                // cropped. A photo taller than the cap is letterboxed.
                if (!sideways)
                  SizedBox(
                    height: mobilePhotoHeight(
                      screen: screen,
                      padding: padding,
                      aspectRatio: photo.aspectRatio,
                    ),
                    child: photoPanel,
                  ),

                // User info row & Photo Actions
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      UserAvatar(
                        initials: photo.user.initials,
                        color: photo.user.avatarColor,
                        size: 36,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              photo.user.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              photo.user.role ?? 'Contributor',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      LikeButton(photoId: photo.id, count: photo.heartCount),
                      const SizedBox(width: 12),
                      // Only the owner or a moderator; firestore.rules refuse anyone else.
                      if (canModify(photo.user.id))
                        PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                          onSelected: (val) async {
                            if (val == 'edit') {
                              EditPhotoDialog.show(context, photo);
                            } else if (val == 'delete') {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Photo?'),
                                  content: const Text(
                                    'Are you sure you want to delete this photo post?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.red,
                                      ),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                // Image file and comments go with it; deleting only
                                // the document would strand both.
                                await PhotoDeletionService().deleteOne(
                                  photoId: photo.id,
                                  imageUrl: photo.imageUrl,
                                );
                                if (context.mounted) {
                                  (onClose ?? () => Navigator.pop(context))();
                                }
                              }
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit, size: 18),
                                  SizedBox(width: 8),
                                  Text('Edit Photo'),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete,
                                    size: 18,
                                    color: Colors.red,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Delete Photo',
                                    style: TextStyle(color: Colors.red),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else
                        SafetyMenuButton(
                          target: ReportTarget.photo(photo),
                          icon: const Icon(
                            Icons.more_vert,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),

                // Where it was taken sits between the photo and the
                // conversation. It opens an in-app map; directions are offered
                // from there. For a photo with no recorded location the button
                // shows disabled, with a line saying why.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: MapLocationButton(photo: photo),
                  ),
                ),

                const Divider(height: 1),

                // Comments header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  // Both children must be able to give ground: a long
                  // category such as "Museums - Historic Sites" overflowed
                  // this row when neither could shrink.
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Comments & Discussion',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.landscape,
                                size: 14,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  photo.location.category.isNotEmpty
                                      ? photo.location.category
                                      : 'Spot',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimalInfoButton(
                      photoId: photo.id,
                      onAnimalsInComments: _showAiNotes,
                    ),
                  ),
                ),

                _Comments(
                  photoId: photo.id,
                  inPage: true,
                  aiNotesKey: _aiNotes,
                ),
              ],
            ),
          ),
        ),
        // Always at hand, however far down the page is scrolled.
        ChatInputBar(hintText: 'Add a comment...', onSend: _send),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (sideways)
              Row(
                children: [
                  SizedBox(
                    width: sidewaysPhotoWidth(
                      screen: screen,
                      padding: padding,
                      aspectRatio: photo.aspectRatio,
                    ),
                    child: photoPanel,
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: page),
                ],
              )
            else
              page,
            // Back button: stays put while the page scrolls under it.
            Positioned(
              top: 8,
              left: 8,
              child: CircleAvatar(
                backgroundColor: Colors.black45,
                radius: 18,
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                    size: 18,
                  ),
                  onPressed: onClose ?? () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The photo's height on the phone layout: its height at full width, capped
/// at 65% of the [screen] inside its system bars ([padding]) so who posted it
/// and the start of the conversation show under it. The whole screen, not
/// the room the keyboard leaves, so the photo keeps its size while someone
/// types.
@visibleForTesting
double mobilePhotoHeight({
  required Size screen,
  required EdgeInsets padding,
  required double aspectRatio,
}) {
  final maxHeight = (screen.height - padding.vertical) * 0.65;
  final width = screen.width - padding.horizontal;
  final natural = width / _safeAspect(aspectRatio);
  // A panorama would otherwise be a thin strip; give it a usable band.
  final minHeight = maxHeight < 200 ? maxHeight : 200.0;
  return natural.clamp(minHeight, maxHeight);
}

/// The photo's width on the phone layout with the phone on its side: its
/// width at the full height of the [screen] inside its system bars
/// ([padding]), so it is never cropped, kept between 30% and 55% of the
/// width so the page beside it stays readable.
@visibleForTesting
double sidewaysPhotoWidth({
  required Size screen,
  required EdgeInsets padding,
  required double aspectRatio,
}) {
  final height = screen.height - padding.vertical;
  final width = screen.width - padding.horizontal;
  return (height * _safeAspect(aspectRatio)).clamp(width * 0.3, width * 0.55);
}

/// Whether the photo and its comments sit side by side at [size] in the
/// wide layout, with who posted it under the photo.
///
/// In a browser that is any window 600 wide. In the app it also takes a
/// screen wider than it is tall: a tablet held upright shows the photo far
/// bigger across the top than squeezed beside the comments. And at least 600
/// tall, as ResponsiveLayout asks: a phone on its side keeps the phone
/// layout, which puts the photo beside a page where who posted it scrolls
/// away with the comments. In the wide layout they were fixed, which left
/// room for part of one comment.
@visibleForTesting
bool showsPhotoBesideChat(Size size, {required bool isWeb}) =>
    size.width >= Breakpoints.mobile &&
    (isWeb || (size.width > size.height && size.height >= 600));

/// Width / height. Photos stored before aspect ratios were recorded, or with
/// a bad value, fall back to square; BoxFit.contain keeps them uncropped.
double _safeAspect(double ratio) => ratio.isFinite && ratio > 0 ? ratio : 1.0;

/// The AI Naturalist's notes ahead of people's comments, so a visitor finds
/// what the animals are without scrolling past the conversation. Each keeps
/// its order: the notes as the AI posted them, the comments oldest first.
@visibleForTesting
List<Comment> aiNotesFirst(List<Comment> comments) => [
  ...comments.where((comment) => comment.isAi),
  ...comments.where((comment) => !comment.isAi),
];

/// Splits the web modal between photo and chat.
///
/// The photo panel takes the width the photo needs at full height, and the
/// chat flexes between 340 and 460 around it, so the photo is shown whole
/// without wide side bars; the modal shrinks to fit rather than padding a
/// portrait with black. In a narrow window (this layout starts at 600px) the
/// bounds give way, the chat never taking more than half, so the two panels
/// always fit in [maxWidth].
@visibleForTesting
({double photoWidth, double chatWidth}) webModalSplit({
  required double maxWidth,
  required double height,
  required double aspectRatio,
}) {
  const chatMin = 340.0, chatMax = 460.0;
  // Under the photo: the user bar and the map button.
  const photoFooterHeight = 110.0;
  // Below this the user bar's name, heart and menu start to crowd.
  const photoMinWidth = 320.0;

  final room = maxWidth - 1; // the divider
  final photoNeeds = (height - photoFooterHeight) * _safeAspect(aspectRatio);
  final chatWidth = math.min(
    (room - photoNeeds).clamp(chatMin, chatMax),
    room / 2,
  );
  final photoRoom = room - chatWidth;
  final photoWidth = photoNeeds
      .clamp(math.min(photoMinWidth, photoRoom), photoRoom)
      .toDouble();
  return (photoWidth: photoWidth, chatWidth: chatWidth);
}

// ── Wide: photo left, comments right ──────────────────

class _WidePictureChat extends StatelessWidget {
  final PhotoPost photo;
  final VoidCallback? onClose;

  /// The whole screen, as on a tablet, rather than a modal over the page.
  final bool fillScreen;

  const _WidePictureChat({
    required this.photo,
    this.onClose,
    this.fillScreen = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fillScreen ? Colors.white : Colors.black26,
      body: SafeArea(
        top: fillScreen,
        bottom: fillScreen,
        child: Center(
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Size the modal to the available window space (minus margin)
              // so it never gets clipped/overlapped when the browser is resized.
              final maxWidth = fillScreen
                  ? constraints.maxWidth
                  : (constraints.maxWidth * 0.85).clamp(360.0, 1400.0);
              final height = fillScreen
                  ? constraints.maxHeight
                  : (constraints.maxHeight * 0.85).clamp(360.0, 820.0);

              final split = webModalSplit(
                maxWidth: maxWidth,
                height: height,
                aspectRatio: photo.aspectRatio,
              );
              final chatWidth = split.chatWidth;
              // Filling the screen, the photo panel takes all the rest and
              // letterboxes the photo; a modal shrinks to the photo instead.
              final photoWidth = fillScreen
                  ? maxWidth - 1 - chatWidth
                  : split.photoWidth;
              final width = photoWidth + 1 + chatWidth; // 1: the divider
              return Container(
                width: width,
                height: height,
                margin: fillScreen ? null : const EdgeInsets.all(40),
                decoration: fillScreen
                    ? const BoxDecoration(color: Colors.white)
                    : BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 32,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    // Left: Photo
                    SizedBox(
                      width: photoWidth,
                      child: Column(
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: Colors.black,
                                  child: TapToEnlarge(
                                    photo: photo,
                                    child: AppNetworkImage(
                                      photo.imageUrl,
                                      fit: BoxFit.contain,
                                      // Shown on black: dark loading and error states.
                                      onDark: true,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 12,
                                  left: 12,
                                  right: 12,
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: LocationPill(
                                      locationName: photoLabel(photo),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // User info bar
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            color: Colors.white,
                            child: Row(
                              children: [
                                UserAvatar(
                                  initials: photo.user.initials,
                                  color: photo.user.avatarColor,
                                  size: 32,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        photo.user.name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${photo.user.role ?? "Contributor"} · Bay Area',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                LikeButton(
                                  photoId: photo.id,
                                  count: photo.heartCount,
                                ),
                                const SizedBox(width: 12),
                                // Only the owner or a moderator; firestore.rules refuse anyone else.
                                if (canModify(photo.user.id))
                                  PopupMenuButton<String>(
                                    icon: const Icon(
                                      Icons.more_vert,
                                      size: 20,
                                      color: AppColors.textSecondary,
                                    ),
                                    onSelected: (val) async {
                                      if (val == 'edit') {
                                        EditPhotoDialog.show(context, photo);
                                      } else if (val == 'delete') {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Delete Photo?'),
                                            content: const Text(
                                              'Are you sure you want to delete this photo post?',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const Text('Cancel'),
                                              ),
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                style: TextButton.styleFrom(
                                                  foregroundColor: Colors.red,
                                                ),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirm == true) {
                                          // Image file and comments go with it.
                                          await PhotoDeletionService()
                                              .deleteOne(
                                                photoId: photo.id,
                                                imageUrl: photo.imageUrl,
                                              );
                                          if (context.mounted) {
                                            (onClose ??
                                                () => Navigator.pop(context))();
                                          }
                                        }
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit, size: 18),
                                            SizedBox(width: 8),
                                            Text('Edit Photo'),
                                          ],
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.delete,
                                              size: 18,
                                              color: Colors.red,
                                            ),
                                            SizedBox(width: 8),
                                            Text(
                                              'Delete Photo',
                                              style: TextStyle(
                                                color: Colors.red,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  SafetyMenuButton(
                                    target: ReportTarget.photo(photo),
                                    icon: const Icon(
                                      Icons.more_vert,
                                      size: 20,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // The map button sits on its own row under the photo rather than
                          // as an icon in the crowded user bar, where it was easy to miss.
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                            child: SizedBox(
                              width: double.infinity,
                              child: MapLocationButton(
                                photo: photo,
                                prominent: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const VerticalDivider(width: 1),

                    // Right: Comments
                    SizedBox(
                      width: chatWidth,
                      child: Column(
                        children: [
                          // Close button, beside the AI button.
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: AnimalInfoButton(photoId: photo.id),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 20),
                                  onPressed:
                                      onClose ?? () => Navigator.pop(context),
                                ),
                              ],
                            ),
                          ),

                          // Comments stream
                          Expanded(child: _Comments(photoId: photo.id)),

                          // Input
                          ChatInputBar(
                            hintText: 'Add a comment...',
                            onSend: (text) =>
                                _addComment(context, photo.id, text),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// ── Shared Comment Tile ───────────────────────────────

class _CommentTile extends StatelessWidget {
  final String photoId;
  final Comment comment;

  const _CommentTile({required this.photoId, required this.comment});

  Future<void> _confirmAndDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete comment?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.heartRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await runUserAction(
      context,
      () => FirestoreService().deleteComment(photoId, comment.id),
      failureMessage: 'That comment was not deleted. Please try again.',
    );
  }

  void _showEditCommentDialog(BuildContext context) {
    final controller = TextEditingController(text: comment.text);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Comment ✏️'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: maxPostLength,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            hintText: 'Update your comment...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newText = controller.text.trim();
              if (newText.isNotEmpty && comment.id.isNotEmpty) {
                final saved = await runUserAction(
                  ctx,
                  () => FirestoreService().updateComment(
                    photoId,
                    comment.id,
                    newText,
                  ),
                  failureMessage: 'Your edit was not saved. Please try again.',
                );
                // Kept open on failure, so the edit is not lost.
                if (!saved) return;
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (comment.isAi) {
      // Only a moderator passes canModify for the AI's comments.
      return AiCommentTile(
        comment: comment,
        onDelete: canModify(comment.user.id)
            ? () => _confirmAndDelete(context)
            : null,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            initials: comment.user.initials,
            color: comment.user.avatarColor,
            size: 30,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      comment.user.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (comment.id.isNotEmpty && canModify(comment.user.id))
                      PopupMenuButton<String>(
                        icon: const Icon(
                          Icons.more_horiz,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onSelected: (val) async {
                          if (val == 'edit') {
                            _showEditCommentDialog(context);
                          } else if (val == 'delete') {
                            await _confirmAndDelete(context);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, size: 16),
                                SizedBox(width: 6),
                                Text('Edit Comment'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, size: 16, color: Colors.red),
                                SizedBox(width: 6),
                                Text(
                                  'Delete Comment',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    // Everyone else may report it, or block its author.
                    else if (comment.id.isNotEmpty)
                      SafetyMenuButton(
                        target: ReportTarget.comment(photoId, comment),
                        compact: true,
                        icon: const Icon(
                          Icons.more_horiz,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  comment.text,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      comment.timestamp,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (comment.heartCount > 0) ...[
                      const SizedBox(width: 10),
                      HeartCount(count: comment.heartCount, iconSize: 12),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A photo's comments, live, oldest first: a list that scrolls by itself,
/// or with [inPage] all of them, for a page that scrolls them with the
/// photo.
class _Comments extends StatelessWidget {
  final String photoId;
  final bool inPage;

  /// On the AI's notes, for the page to scroll them into view.
  final GlobalKey? aiNotesKey;

  const _Comments({
    required this.photoId,
    this.inPage = false,
    this.aiNotesKey,
  });

  @override
  Widget build(BuildContext context) {
    return LiveData<List<Comment>>(
      identity: photoId,
      stream: () => FirestoreService().streamComments(photoId),
      errorMessage: 'Comments could not be loaded.',
      builder: (context, all) {
        final comments = aiNotesFirst(all);
        if (comments.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'No comments yet. Leave a comment! 💬',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          );
        }
        if (inPage) {
          final notes = [
            for (final comment in comments)
              if (comment.isAi)
                _CommentTile(photoId: photoId, comment: comment),
          ];
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (notes.isNotEmpty)
                  Column(
                    key: aiNotesKey,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: notes,
                  ),
                for (final comment in comments)
                  if (!comment.isAi)
                    _CommentTile(photoId: photoId, comment: comment),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: comments.length,
          itemBuilder: (context, index) =>
              _CommentTile(photoId: photoId, comment: comments[index]),
        );
      },
    );
  }
}
