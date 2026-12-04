import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/message.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  // get all users
  Stream<List<Map<String, dynamic>>> getUsersStream() {
    return _firestore.collection("Users").snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final user = doc.data();

        return user;
      }).toList();
    });
  }

  /// Same chat room id for the same 2 people, whoever opens the chat:
  /// sort the two uids and join them with "_".
  static String chatRoomIdFor(String a, String b) {
    final ids = [a, b];
    ids.sort(); // sort the ids (this ensure the chatroomID is the same for any 2 people)
    return ids.join('_');
  }

  // send message
  Future<void> sendMessage(String receiverId, message) async {
    final String currentUserId = _firebaseAuth.currentUser!.uid;
    final String? currentUserEmail = _firebaseAuth.currentUser!.email;
    final Timestamp timestamp = Timestamp.now();
    MessageModel newMessage = MessageModel(
      senderId: currentUserId,
      senderEmail: currentUserEmail ?? "",
      receiverId: receiverId,
      message: message,
      timestamp: timestamp,
    );

    // construct chat room ID for the two users (sorted to ensure uniqueness)
    String chatRoomID = chatRoomIdFor(currentUserId, receiverId);

    final room = _firestore.collection("chat_rooms").doc(chatRoomID);

    // Room summary (participants + last message) used by the chat list
    // preview. Without this the parent doc would not exist ("phantom" doc)
    // and only the messages sub-collection would be stored.
    final batch = _firestore.batch();
    batch.set(room, {
      'participants': [currentUserId, receiverId],
      'lastMessage': message,
      'lastSenderId': currentUserId,
      'lastTimestamp': timestamp,
    }, SetOptions(merge: true));

    // add new message to database
    batch.set(room.collection("messages").doc(), newMessage.toMap());
    await batch.commit();
  }

  // get message
  // includeMetadataChanges = true so the UI also gets an update when a
  // pending (local) write is confirmed by the server -> "sending…" -> ✓
  Stream<QuerySnapshot> getMessage(String userID, otherUserID) {
    String chatRoomID = chatRoomIdFor(userID, otherUserID);

    return _firestore
        .collection("chat_rooms")
        .doc(chatRoomID)
        .collection("messages")
        .orderBy('timestamp', descending: true)
        .snapshots(includeMetadataChanges: true);
  }

  // ENHANCEMENT 3: mark the other person's messages as seen.
  Future<void> markAsSeen({
    required String currentUserId,
    required String otherUserId,
    required List<String> messageIds,
  }) async {
    if (messageIds.isEmpty) return;
    final messages = _firestore
        .collection("chat_rooms")
        .doc(chatRoomIdFor(currentUserId, otherUserId))
        .collection("messages");
    final batch = _firestore.batch();
    for (final id in messageIds) {
      batch.update(messages.doc(id), {
        'seen': true,
        'seenAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  // Chat list preview: every room I'm part of, keyed by the OTHER user's uid.
  Stream<Map<String, Map<String, dynamic>>> getMyRoomsStream(String myUid) {
    return _firestore
        .collection("chat_rooms")
        .where('participants', arrayContains: myUid)
        .snapshots()
        .map((snapshot) {
          final rooms = <String, Map<String, dynamic>>{};
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final participants = List<String>.from(data['participants'] ?? []);
            final other = participants.firstWhere(
              (p) => p != myUid,
              orElse: () => myUid, // chatting with yourself
            );
            rooms[other] = data;
          }
          return rooms;
        });
  }

  Future<String?> getUidByEmail(String email) async {
    final q = await _firestore
        .collection('Users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();
    if (q.docs.isEmpty) return null;
    // Ensure your Users doc actually stores the Firebase Auth UID in a field `uid`
    return (q.docs.first.data()['uid'] ?? '').toString();
  }
}
