import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../constants.dart';
import '../services/chat_service.dart';
import '../services/user_service.dart';
import '../widgets/custom_text.dart';
import 'chat_detailscreen.dart';

// Chat List UI — opened from the FloatingActionButton on HomeScreen.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _searchChatController = TextEditingController();
  final ChatService _chatService = ChatService();
  String? _currentUserEmail;
  String _currentUserId = '';
  bool _isFirebaseUser = true;
  bool _loadingUser = true;
  String _searchText = '';

  // Streams are created once (not on every rebuild while typing a search),
  // otherwise the StreamBuilders would re-subscribe and flicker.
  Stream<Map<String, Map<String, dynamic>>>? _roomsStream;
  late final Stream<List<Map<String, dynamic>>> _usersStream = _chatService
      .getUsersStream();

  @override
  void initState() {
    super.initState();
    _loadCurrentUserEmail();
  }

  Future<void> _loadCurrentUserEmail() async {
    final userData = await userService.value.getUserData();
    if (!mounted) return;
    setState(() {
      _currentUserEmail = userData['email'];
      _currentUserId = (userData['uid'] ?? '').toString();
      _isFirebaseUser = userData['loginType'] == 'firebase';
      _loadingUser = false;
      if (_isFirebaseUser) {
        _roomsStream = _chatService.getMyRoomsStream(_currentUserId);
      }
    });
  }

  @override
  void dispose() {
    _searchChatController.dispose();
    super.dispose();
  }

  // ENHANCEMENT 1: hide the logged-in user from the list.
  bool _isMe(Map<String, dynamic> user) {
    final uid = (user['uid'] ?? '').toString();
    final email = (user['email'] ?? '').toString().toLowerCase();
    return (uid.isNotEmpty && uid == _currentUserId) ||
        (email.isNotEmpty && email == (_currentUserEmail ?? '').toLowerCase());
  }

  // ENHANCEMENT 2: match the search text against name, username and email.
  bool _matchesSearch(Map<String, dynamic> user) {
    final q = _searchText.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      user['firstName'],
      user['lastName'],
      '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}',
      user['username'],
      user['email'],
    ].map((e) => (e ?? '').toString().toLowerCase());
    return haystack.any((field) => field.contains(q));
  }

  String _displayName(Map<String, dynamic> user) {
    final name = '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'.trim();
    if (name.isNotEmpty) return name;
    return (user['username'] ?? user['email'] ?? 'Unknown').toString();
  }

  String _timeLabel(Timestamp? ts) {
    if (ts == null) return '';
    final d = ts.toDate();
    final now = DateTime.now();
    final sameDay =
        d.year == now.year && d.month == now.month && d.day == now.day;
    final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final mm = d.minute.toString().padLeft(2, '0');
    return sameDay
        ? '$hh:$mm ${d.hour < 12 ? 'AM' : 'PM'}'
        : '${d.month}/${d.day}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: CustomText(
          text: 'Chats',
          fontSize: 20.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
      body: _loadingUser
          ? const Center(child: CircularProgressIndicator())
          : !_isFirebaseUser
          ? _notice(
              Icons.lock_outline,
              'Chat uses Firebase.\nLog in with a Firebase account to chat.',
            )
          : _buildList(),
    );
  }

  Widget _buildList() {
    return SingleChildScrollView(
      child: Column(
        children: [
          SizedBox(height: 20.h),
          // ENHANCEMENT 2: search bar at the top of the chat list
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 23.w),
            child: TextField(
              controller: _searchChatController,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _searchText = value),
              decoration: InputDecoration(
                hintText: 'Search by name or email...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: (_searchChatController.text.isNotEmpty)
                    ? IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.cancel),
                        onPressed: () {
                          setState(() {
                            _searchChatController.clear();
                            _searchText = '';
                          });
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          SizedBox(height: 10.h),

          // Room previews (last message per conversation)
          StreamBuilder<Map<String, Map<String, dynamic>>>(
            stream: _roomsStream,
            builder: (context, roomsSnap) {
              final rooms = roomsSnap.data ?? {};

              // Users Stream
              return StreamBuilder<List<Map<String, dynamic>>>(
                stream: _usersStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Container(
                      height: ScreenUtil().screenHeight * 0.6,
                      padding: EdgeInsets.all(16.sp),
                      child: const Center(
                        child: CircularProgressIndicator.adaptive(),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return _notice(Icons.error_outline, 'Error loading users');
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return _notice(Icons.people_outline, 'No users found');
                  }

                  // ENHANCEMENT 1 + 2: exclude me, then apply the search
                  final users =
                      snapshot.data!
                          .where((u) => !_isMe(u))
                          .where(_matchesSearch)
                          .toList()
                        // most recent conversation first
                        ..sort((a, b) {
                          final ta =
                              rooms[a['uid']]?['lastTimestamp'] as Timestamp?;
                          final tb =
                              rooms[b['uid']]?['lastTimestamp'] as Timestamp?;
                          if (ta == null && tb == null) {
                            return _displayName(a).compareTo(_displayName(b));
                          }
                          if (ta == null) return 1;
                          if (tb == null) return -1;
                          return tb.compareTo(ta);
                        });

                  if (users.isEmpty) {
                    return _notice(
                      Icons.search_off,
                      _searchText.isEmpty
                          ? 'No other users yet'
                          : 'No users match "$_searchText"',
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final user = users[index];
                      final room = rooms[user['uid']];
                      final lastMessage = room?['lastMessage']?.toString();
                      final lastFromMe =
                          room?['lastSenderId'] == _currentUserId;
                      final name = _displayName(user);

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => ChatDetailScreen(
                                currentUserEmail: _currentUserEmail!,
                                tappedUser: user,
                              ),
                            ),
                          );
                        },
                        child: Card(
                          elevation: 0.5,
                          margin: EdgeInsets.only(bottom: 8.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                          child: ListTile(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 4.h,
                            ),
                            leading: CircleAvatar(
                              radius: 24.r,
                              backgroundColor: kPrimary,
                              child: CustomText(
                                text: name.isNotEmpty
                                    ? name[0].toUpperCase()
                                    : '?',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            title: CustomText(
                              text: name,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: CustomText(
                              text: lastMessage != null
                                  ? '${lastFromMe ? 'You: ' : ''}$lastMessage'
                                  : (user['email'] ?? 'No email').toString(),
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w300,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: CustomText(
                              text: _timeLabel(
                                room?['lastTimestamp'] as Timestamp?,
                              ),
                              fontSize: 11.sp,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _notice(IconData icon, String text) {
    return Container(
      height: ScreenUtil().screenHeight * 0.6,
      padding: EdgeInsets.all(16.sp),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48.sp, color: Colors.grey),
            SizedBox(height: 8.h),
            CustomText(
              text: text,
              fontSize: 16.sp,
              textAlign: TextAlign.center,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }
}
