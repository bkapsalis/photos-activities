import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as auth;
import '../../core/models/models.dart';
import '../../core/services/firestore_service.dart';
import '../../core/services/safety_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/user_action.dart';
import '../../core/widgets/live_data.dart';
import '../../core/widgets/shared_widgets.dart';
import '../chat/widgets/chat_widgets.dart';
import 'top_photos.dart';

/// Posts [text] to a location's chat as the signed-in reader. Resolves to
/// whether it was sent; a failure has already been explained to them.
Future<bool> _sendMessage(
  BuildContext context,
  String locationId,
  String text,
) async {
  final currentUser = auth.FirebaseAuth.instance.currentUser;
  if (currentUser == null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Sign in to join the chat.')));
    return false;
  }
  final msg = ChatMessage(
    id: '',
    user: UserProfile.fromFirebaseUser(currentUser),
    text: text,
    timestamp: 'Just now',
  );
  return runUserAction(
    context,
    () => FirestoreService().sendChatMessage(locationId, msg),
    failureMessage: 'Your message was not sent. Please try again.',
    explain: explainBan,
  );
}

/// The Firestore id of a location's chat, from the location's name. Every
/// screen that opens a chat must use this, so they all reach the same one.
String locationChatId(String locationName) =>
    locationName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_');

class LocationChatScreen extends StatelessWidget {
  final String locationId;
  final String? locationName;
  final VoidCallback? onClose;

  const LocationChatScreen({
    super.key,
    required this.locationId,
    this.locationName,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    // In the app, phones and tablets alike get the full-screen chat: the
    // browser's two panels would leave a tablet's chat a narrow strip.
    if (!kIsWeb) {
      return _MobileChatSheet(
        locationId: locationId,
        locationName: locationName,
        onClose: onClose,
      );
    }
    return ResponsiveLayout(
      mobileLayout: _MobileChatSheet(
        locationId: locationId,
        locationName: locationName,
        onClose: onClose,
      ),
      webLayout: _WebChatPanel(
        locationId: locationId,
        locationName: locationName,
        onClose: onClose,
      ),
    );
  }
}

class _MobileChatSheet extends StatelessWidget {
  final String locationId;
  final String? locationName;
  final VoidCallback? onClose;

  const _MobileChatSheet({
    required this.locationId,
    this.locationName,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = locationName ?? locationId;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: onClose ?? () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$displayName Chat',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const Text(
              'Community Discussion',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      // On a tablet, a column of readable width rather than messages
      // strung across the screen.
      body: ReadableWidth(
        maxWidth: 760,
        child: Column(
          children: [
            // Messages Stream
            Expanded(
              child: _ChatMessages(
                locationId: locationId,
                displayName: displayName,
                header: locationName == null
                    ? null
                    : LocationTopPhotos(locationName: locationName!),
              ),
            ),
            // Input Bar
            ChatInputBar(
              hintText: 'Message $displayName community...',
              onSend: (text) => _sendMessage(context, locationId, text),
            ),
          ],
        ),
      ),
    );
  }
}

class _WebChatPanel extends StatelessWidget {
  final String locationId;
  final String? locationName;
  final VoidCallback? onClose;

  const _WebChatPanel({
    required this.locationId,
    this.locationName,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final displayName = locationName ?? locationId;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Row(
        children: [
          // Photo area (left): the place's best-liked photos under its name.
          Expanded(
            flex: 2,
            child: Container(
              color: AppColors.surfaceVariant,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.forum,
                          size: 64,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          displayName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Community Chat',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        if (locationName != null) ...[
                          const SizedBox(height: 32),
                          LocationTopPhotos(
                            locationName: locationName!,
                            large: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Chat panel (right)
          Container(
            width: 360,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(left: BorderSide(color: AppColors.divider)),
            ),
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: AppColors.divider),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$displayName Chat',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: onClose ?? () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),

                // Messages Stream
                Expanded(
                  child: _ChatMessages(
                    locationId: locationId,
                    displayName: displayName,
                  ),
                ),

                // Input Bar
                ChatInputBar(
                  hintText: 'Message $displayName community...',
                  onSend: (text) => _sendMessage(context, locationId, text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A location's messages, live.
class _ChatMessages extends StatelessWidget {
  final String locationId;
  final String displayName;

  /// Above the first message, scrolling away with the rest.
  final Widget? header;

  const _ChatMessages({
    required this.locationId,
    required this.displayName,
    this.header,
  });

  @override
  Widget build(BuildContext context) {
    return LiveData<List<ChatMessage>>(
      identity: locationId,
      stream: () => FirestoreService().streamChatMessages(locationId),
      errorMessage: 'Messages could not be loaded.',
      builder: (context, messages) {
        if (messages.isEmpty) {
          return EmptyChat(displayName: displayName, header: header);
        }
        return ChatMessageList(
          messages: messages,
          locationId: locationId,
          header: header,
        );
      },
    );
  }
}

/// A location's chat before anyone has written in it: the place's photos, if
/// [header] has any, above a note inviting the first message.
///
/// The note is centred in the room the photos leave, and the two scroll
/// together when there is not enough: on a phone turned sideways the photos
/// alone are taller than the space, and a tester saw overflow stripes there.
class EmptyChat extends StatelessWidget {
  final String displayName;

  /// Above the note, scrolling away with it.
  final Widget? header;

  const EmptyChat({super.key, required this.displayName, this.header});

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    return CustomScrollView(
      slivers: [
        if (header != null)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(child: header),
          ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.forum_outlined,
                    size: 48,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No messages yet in $displayName',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Be the first to chat! 💬',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A location's [messages], given oldest first and shown newest at the
/// bottom, where the list opens, as in any chat. A tester found the chat
/// opening on its oldest messages, and a message they sent landing out of
/// sight below them.
class ChatMessageList extends StatefulWidget {
  final List<ChatMessage> messages;
  final String locationId;

  /// Above the oldest message, scrolling away with the rest.
  final Widget? header;

  /// Who is reading: the signed-in user unless a test supplies one.
  final String? viewerId;

  const ChatMessageList({
    super.key,
    required this.messages,
    required this.locationId,
    this.header,
    this.viewerId,
  });

  @override
  State<ChatMessageList> createState() => _ChatMessageListState();
}

class _ChatMessageListState extends State<ChatMessageList> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(ChatMessageList old) {
    super.didUpdateWidget(old);
    final newest = widget.messages.lastOrNull;
    final viewer =
        widget.viewerId ?? auth.FirebaseAuth.instance.currentUser?.uid;
    // The reader's own message, just sent while they were scrolled up
    // among older ones: bring it into view.
    if (newest == null ||
        newest.id == old.messages.lastOrNull?.id ||
        newest.user.id != viewer) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients || _scroll.offset <= 0) return;
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final messages = widget.messages;
    final header = widget.header;
    // Reversed, so it starts at the newest and a new message appears in
    // view. Only as tall as its messages and kept at the top, so a short
    // chat still reads from the top down rather than sinking to the bottom.
    return Align(
      alignment: Alignment.topCenter,
      child: ListView.builder(
        controller: _scroll,
        reverse: true,
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: messages.length + (header == null ? 0 : 1),
        itemBuilder: (context, index) => index == messages.length
            ? Padding(padding: const EdgeInsets.only(bottom: 8), child: header)
            : ChatMessageBubble(
                message: messages[messages.length - 1 - index],
                locationId: widget.locationId,
                viewerId: widget.viewerId,
              ),
      ),
    );
  }
}
