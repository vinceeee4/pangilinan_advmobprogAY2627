import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../widgets/custom_text.dart';

import '../constants.dart';
import '../services/chat_service.dart';
import '../services/user_service.dart';

final ChatService chatService = ChatService();

// ENHANCEMENT 3: Chat Detail Screen — redesign
//   * modern layout: avatar header, gradient bubbles with tails, date chips,
//     rounded pill composer with animated send button
//   * clear sender/receiver distinction (side, color, corner "tail")
//   * sending states: 🕓 "sending…" (pending write) → ✓ delivered → ✓✓ seen
//   * fade + slide animation when a message appears
class ChatDetailScreen extends StatefulWidget {
  final String currentUserEmail;
  final Map<String, dynamic> tappedUser;

  const ChatDetailScreen({
    super.key,
    required this.currentUserEmail,
    required this.tappedUser,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final FocusNode _msgFocus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();

  late Future<String> _currentUserIdFuture;
  Stream<QuerySnapshot>? _messagesStream;

  bool _hasText = false;

  /// Message ids that already played their entry animation.
  final Set<String> _animatedIds = {};

  /// Message ids we already asked Firestore to mark as seen.
  final Set<String> _seenRequested = {};

  /// True until the first snapshot arrives, so old messages don't all
  /// animate at once when the chat opens.
  bool _firstLoad = true;

  @override
  void initState() {
    super.initState();
    _currentUserIdFuture = _getCurrentUserId();
    _msgCtrl.addListener(() {
      final has = _msgCtrl.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  Future<String> _getCurrentUserId() async {
    final userData = await userService.value.getUserData();
    return (userData['uid'] ?? '').toString();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _msgFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // ENHANCEMENT 3: the text box is cleared immediately and the message
  // shows up right away with a "sending…" state (Firestore pending write)
  // instead of being hidden until the write finishes.
  Future<void> _send(String currentUserId, String receiverId) async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;

    _msgCtrl.clear();
    _msgFocus.requestFocus();

    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0.0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }

    try {
      await chatService.sendMessage(receiverId, text);
    } catch (e) {
      if (!mounted) return;
      _msgCtrl.text = text; // give the text back so it can be re-sent
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to send: $e')));
    }
  }

  // ENHANCEMENT 3: mark the other person's unseen messages as seen.
  void _markSeen(
    List<QueryDocumentSnapshot> docs,
    String currentUserId,
    String otherUserId,
  ) {
    if (currentUserId == otherUserId) return; // chatting with yourself
    final ids = <String>[];
    for (final d in docs) {
      if (d.metadata.hasPendingWrites) continue;
      final data = d.data() as Map<String, dynamic>;
      if (data['receiverId'] == currentUserId &&
          data['senderId'] == otherUserId &&
          data['seen'] != true &&
          !_seenRequested.contains(d.id)) {
        ids.add(d.id);
      }
    }
    if (ids.isEmpty) return;
    _seenRequested.addAll(ids);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      chatService.markAsSeen(
        currentUserId: currentUserId,
        otherUserId: otherUserId,
        messageIds: ids,
      );
    });
  }

  String _name() {
    final u = widget.tappedUser;
    final name = '${u['firstName'] ?? ''} ${u['lastName'] ?? ''}'.trim();
    if (name.isNotEmpty) return name;
    return (u['username'] ?? u['email'] ?? 'Chat').toString();
  }

  @override
  Widget build(BuildContext context) {
    final tappedUserId = (widget.tappedUser['uid'] ?? '').toString();
    final tappedUserName = _name();

    return FutureBuilder<String>(
      future: _currentUserIdFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.hasError || !snap.hasData || snap.data!.isEmpty) {
          return const Scaffold(
            body: Center(child: Text('Error loading user data')),
          );
        }

        final currentUserId = snap.data!;
        _messagesStream ??= chatService.getMessage(currentUserId, tappedUserId);
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          backgroundColor: scheme.surfaceContainerLowest,
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                CircleAvatar(
                  radius: 18.r,
                  backgroundColor: kAccent,
                  child: CustomText(
                    text: tappedUserName[0].toUpperCase(),
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomText(
                        text: tappedUserName,
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      CustomText(
                        text: (widget.tappedUser['email'] ?? '').toString(),
                        fontSize: 11.sp,
                        color: Colors.white70,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              if (currentUserId == tappedUserId)
                MaterialBanner(
                  content: const Text(
                    'This is your own account — messages go to a private '
                    'room with just you.',
                  ),
                  actions: const [SizedBox.shrink()],
                ),
              // Messages
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: _messagesStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Error loading messages: ${snapshot.error}',
                        ),
                      );
                    }

                    final docs = snapshot.data?.docs ?? [];
                    _markSeen(docs, currentUserId, tappedUserId);

                    if (_firstLoad) {
                      _animatedIds.addAll(docs.map((d) => d.id));
                      _firstLoad = false;
                    }

                    if (docs.isEmpty) {
                      return _EmptyChat(name: tappedUserName);
                    }

                    // newest message sent by me (shows the status label)
                    final latestMineIndex = docs.indexWhere(
                      (d) =>
                          (d.data() as Map<String, dynamic>)['senderId'] ==
                          currentUserId,
                    );

                    return ListView.builder(
                      controller: _scrollCtrl,
                      reverse: true,
                      padding: EdgeInsets.symmetric(
                        vertical: 12.h,
                        horizontal: 10.w,
                      ),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        final msgText = (data['message'] ?? '').toString();
                        final senderId = (data['senderId'] ?? '').toString();
                        final isMe = senderId == currentUserId;
                        final ts = data['timestamp'] is Timestamp
                            ? (data['timestamp'] as Timestamp).toDate()
                            : DateTime.now();

                        final status = doc.metadata.hasPendingWrites
                            ? _SendStatus.sending
                            : (data['seen'] == true
                                  ? _SendStatus.seen
                                  : _SendStatus.delivered);

                        // Date chip when the day changes (list is reversed:
                        // index + 1 is the OLDER message).
                        final olderTs = index + 1 < docs.length
                            ? ((docs[index + 1].data()
                                      as Map<String, dynamic>)['timestamp']
                                  as Timestamp?)
                            : null;
                        final showDate =
                            olderTs == null || !_sameDay(olderTs.toDate(), ts);

                        final animate = !_animatedIds.contains(doc.id);
                        _animatedIds.add(doc.id);

                        return Column(
                          children: [
                            if (showDate) _DateChip(date: ts),
                            _AnimatedBubble(
                              key: ValueKey(doc.id),
                              animate: animate,
                              fromRight: isMe,
                              child: _Bubble(
                                text: msgText.isNotEmpty ? msgText : '[empty]',
                                isMe: isMe,
                                time: ts,
                                status: isMe ? status : null,
                                showStatusLabel: index == latestMineIndex,
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),

              // Composer
              SafeArea(
                top: false,
                child: Container(
                  padding: EdgeInsets.fromLTRB(10.w, 8.h, 10.w, 8.h),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _msgCtrl,
                          focusNode: _msgFocus,
                          textInputAction: TextInputAction.send,
                          textCapitalization: TextCapitalization.sentences,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) =>
                              _send(currentUserId, tappedUserId),
                          decoration: InputDecoration(
                            hintText: 'Type a message…',
                            hintStyle: const TextStyle(fontFamily: 'Poppins'),
                            filled: true,
                            fillColor: scheme.surfaceContainerHighest,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16.w,
                              vertical: 12.h,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24.r),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      // Animated send button: grows + turns gold when
                      // there is text to send.
                      AnimatedScale(
                        scale: _hasText ? 1.0 : 0.85,
                        duration: const Duration(milliseconds: 180),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color: _hasText ? kAccent : Colors.grey.shade400,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(Icons.send_rounded),
                            color: Colors.black87,
                            onPressed: _hasText
                                ? () => _send(currentUserId, tappedUserId)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

enum _SendStatus { sending, delivered, seen }

/// One chat bubble.
class _Bubble extends StatelessWidget {
  final String text;
  final bool isMe;
  final DateTime time;
  final _SendStatus? status;
  final bool showStatusLabel;

  const _Bubble({
    required this.text,
    required this.isMe,
    required this.time,
    required this.status,
    required this.showStatusLabel,
  });

  String get _time {
    final h = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m ${time.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textColor = isMe ? Colors.white : scheme.onSurface;
    final metaColor = isMe ? Colors.white70 : Colors.grey;

    final radius = Radius.circular(18.r);
    final tail = Radius.circular(4.r);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.symmetric(vertical: 3.h),
            padding: EdgeInsets.fromLTRB(14.w, 10.h, 12.w, 6.h),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            decoration: BoxDecoration(
              // sender = navy gradient, receiver = neutral surface
              gradient: isMe
                  ? const LinearGradient(
                      colors: [kPrimary, Color(0xFF4F5FBF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              color: isMe ? null : scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.only(
                topLeft: radius,
                topRight: radius,
                bottomLeft: isMe ? radius : tail,
                bottomRight: isMe ? tail : radius,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  child: CustomText(
                    text: text,
                    fontSize: 15.sp,
                    color: textColor,
                  ),
                ),
                SizedBox(height: 2.h),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomText(text: _time, fontSize: 10.sp, color: metaColor),
                    if (status != null) ...[
                      SizedBox(width: 4.w),
                      _StatusIcon(status: status!),
                    ],
                  ],
                ),
              ],
            ),
          ),
          // "Sending…" / "Delivered" / "Seen" under my latest message
          if (status != null && showStatusLabel)
            Padding(
              padding: EdgeInsets.only(right: 4.w, bottom: 2.h),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: CustomText(
                  key: ValueKey(status),
                  text: switch (status!) {
                    _SendStatus.sending => 'Sending…',
                    _SendStatus.delivered => 'Delivered',
                    _SendStatus.seen => 'Seen',
                  },
                  fontSize: 10.sp,
                  color: Colors.grey,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 🕓 sending, ✓ delivered, ✓✓ (gold) seen — animated between states.
class _StatusIcon extends StatelessWidget {
  final _SendStatus status;
  const _StatusIcon({required this.status});

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color color) = switch (status) {
      _SendStatus.sending => (Icons.schedule, Colors.white70),
      _SendStatus.delivered => (Icons.done, Colors.white70),
      _SendStatus.seen => (Icons.done_all, kAccent),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, anim) =>
          ScaleTransition(scale: anim, child: child),
      child: Icon(icon, key: ValueKey(status), size: 14.sp, color: color),
    );
  }
}

/// Fade + slide-in animation for a newly arrived message.
class _AnimatedBubble extends StatefulWidget {
  final bool animate;
  final bool fromRight;
  final Widget child;

  const _AnimatedBubble({
    super.key,
    required this.animate,
    required this.fromRight,
    required this.child,
  });

  @override
  State<_AnimatedBubble> createState() => _AnimatedBubbleState();
}

class _AnimatedBubbleState extends State<_AnimatedBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: widget.animate ? 0 : 1,
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOut,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: Offset(widget.fromRight ? 0.25 : -0.25, 0.15),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// "Today" / "Yesterday" / "Oct 25, 2026" separator.
class _DateChip extends StatelessWidget {
  final DateTime date;
  const _DateChip({required this.date});

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String get _label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${_months[date.month - 1]} ${date.day}, ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10.h),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: CustomText(text: _label, fontSize: 11.sp, color: Colors.grey),
      ),
    );
  }
}

/// Shown when the conversation has no messages yet.
class _EmptyChat extends StatelessWidget {
  final String name;
  const _EmptyChat({required this.name});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.waving_hand_rounded, size: 48.sp, color: kAccent),
          SizedBox(height: 8.h),
          CustomText(
            text: 'Say hi to $name!',
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
          ),
          CustomText(
            text: 'No messages yet',
            fontSize: 12.sp,
            color: Colors.grey,
          ),
        ],
      ),
    );
  }
}
