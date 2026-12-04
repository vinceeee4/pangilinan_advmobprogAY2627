import 'dart:convert';

import 'package:http/http.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// Our own User model is imported with a prefix because firebase_auth
// also has a class called `User`.
import '../models/user.dart' as model;

/// One shared UserService for the whole app (handout pattern).
ValueNotifier<UserService> userService = ValueNotifier(UserService());

class UserService {
  Map<String, dynamic> data = {};

  /// SharedPreferences keys that belong to the logged-in session.
  /// logout() removes only these, so locally saved sign-up profiles
  /// (key `profile_<uid>`) are kept.
  static const List<String> _sessionKeys = [
    'id',
    'uid',
    'loginType',
    'username',
    'email',
    'firstName',
    'lastName',
    'gender',
    'image',
    'age',
    'contactNo',
    'accessToken',
    'refreshToken',
    'token',
  ];

  // ===========================================================================
  //  DUMMYJSON (Lab 4 code)
  // ===========================================================================

  /// POST $host/auth/login -> user data + tokens
  Future<Map<String, dynamic>> loginUser(
    String username,
    String password,
  ) async {
    final response = await post(
      Uri.parse('$host/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'password': password,
        'expiresInMins': 60,
      }),
    );

    if (response.statusCode == 200) {
      data = jsonDecode(response.body);
      data['loginType'] = model.LoginType.dummyJson;
      await saveUserData(data);
      return data;
    } else {
      throw Exception(_apiMessage(response.body));
    }
  }

  /// **Save User Data to SharedPreferences**
  /// Save user data from API response based on User model
  Future<void> saveUserData(Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    final user = model.User.fromJson(userData);

    await prefs.setInt('id', user.id);
    await prefs.setString('uid', user.uid);
    await prefs.setString('loginType', user.loginType);
    await prefs.setString('username', user.username);
    await prefs.setString('email', user.email);
    await prefs.setString('firstName', user.firstName);
    await prefs.setString('lastName', user.lastName);
    await prefs.setString('gender', user.gender);
    await prefs.setString('image', user.image);
    await prefs.setInt('age', user.age);
    await prefs.setString('contactNo', user.contactNo);
    await prefs.setString('accessToken', user.accessToken);
    await prefs.setString('refreshToken', user.refreshToken);

    // Support generic token key if present in API response
    if (userData.containsKey('token')) {
      await prefs.setString('token', userData['token'] ?? '');
    } else if (user.accessToken.isNotEmpty) {
      await prefs.setString('token', user.accessToken);
    }
  }

  /// Retrieve user data from SharedPreferences
  Future<Map<String, dynamic>> getUserData() async {
    final prefs = await SharedPreferences.getInstance();

    return {
      'id': prefs.getInt('id') ?? 0,
      'uid': prefs.getString('uid') ?? '',
      'loginType': prefs.getString('loginType') ?? model.LoginType.dummyJson,
      'username': prefs.getString('username') ?? '',
      'email': prefs.getString('email') ?? '',
      'firstName': prefs.getString('firstName') ?? '',
      'lastName': prefs.getString('lastName') ?? '',
      'gender': prefs.getString('gender') ?? '',
      'image': prefs.getString('image') ?? '',
      'age': prefs.getInt('age') ?? 0,
      'contactNo': prefs.getString('contactNo') ?? '',
      'accessToken': prefs.getString('accessToken') ?? '',
      'refreshToken': prefs.getString('refreshToken') ?? '',
      'token': prefs.getString('token') ?? prefs.getString('accessToken') ?? '',
    };
  }

  /// Retrieve User model from SharedPreferences
  Future<model.User> getUser() async {
    final userData = await getUserData();
    return model.User.fromJson(userData);
  }

  /// **Check if User is Logged In**
  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('accessToken') ?? prefs.getString('token');
    if (token == null || token.isEmpty) return false;

    // A Firebase session is only valid while FirebaseAuth still has a user
    // (e.g. the account could have been deleted from the console).
    if (prefs.getString('loginType') == model.LoginType.firebase) {
      // On a cold start Firebase restores its saved session asynchronously,
      // so wait for the first auth-state event instead of reading
      // currentUser immediately (it can still be null for a moment).
      final restored = await authStateChanges.first.timeout(
        const Duration(seconds: 5),
        onTimeout: () => currentUser,
      );
      return restored != null;
    }
    return true;
  }

  /// **Logout and Clear User Data**
  // Lab 5 - ENHANCEMENT 1: also signs out of Firebase.
  Future<void> logout() async {
    try {
      if (currentUser != null) await signOut();
      final prefs = await SharedPreferences.getInstance();
      for (final key in _sessionKeys) {
        await prefs.remove(key);
      }
    } catch (e) {
      throw Exception('Failed to log out: $e');
    }
  }

  // Lab 5 - ENHANCEMENT 2: DummyJSON token refresh.
  // POST $host/auth/refresh { refreshToken } -> new accessToken/refreshToken
  Future<void> refreshDummyToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refreshToken') ?? '';
    if (refreshToken.isEmpty) return;

    final response = await post(
      Uri.parse('$host/auth/refresh'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refreshToken': refreshToken, 'expiresInMins': 60}),
    );
    if (response.statusCode == 200) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final access = (body['accessToken'] ?? '').toString();
      if (access.isNotEmpty) {
        await prefs.setString('accessToken', access);
        await prefs.setString('token', access);
      }
      final refresh = (body['refreshToken'] ?? '').toString();
      if (refresh.isNotEmpty) await prefs.setString('refreshToken', refresh);
    }
  }

  // Lab 5 - ENHANCEMENT 3: DummyJSON "update user" (PUT /users/{id}).
  // DummyJSON simulates the update (not saved on the server), so the new
  // values are also written to SharedPreferences.
  Future<void> updateDummyUser(int id, Map<String, dynamic> fields) async {
    final response = await put(
      Uri.parse('$host/users/$id'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(fields),
    );
    if (response.statusCode != 200) {
      throw Exception(_apiMessage(response.body));
    }
    final prefs = await SharedPreferences.getInstance();
    if (fields['username'] != null) {
      await prefs.setString('username', fields['username']);
    }
  }

  // Lab 5 - ENHANCEMENT 3: DummyJSON "delete user" (DELETE /users/{id}).
  Future<void> deleteDummyUser(int id) async {
    final response = await delete(Uri.parse('$host/users/$id'));
    if (response.statusCode != 200) {
      throw Exception(_apiMessage(response.body));
    }
    await logout();
  }

  /// Pulls the "message" field out of a DummyJSON error body.
  String _apiMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {
      // body was not JSON; fall through and return it as-is
    }
    return body;
  }

  // ===========================================================================
  //  FIREBASE AUTH (Lab 5 handout code)
  // ===========================================================================

  final FirebaseAuth firebaseAuth = FirebaseAuth.instance;

  // Lab 6: Firestore "Users" collection (one document per Firebase uid).
  // The chat list reads this collection, so every Firebase account must
  // have a document here.
  final CollectionReference<Map<String, dynamic>> usersCollection =
      FirebaseFirestore.instance.collection('Users');

  User? get currentUser => firebaseAuth.currentUser;

  Stream<User?> get authStateChanges => firebaseAuth.authStateChanges();

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    return await firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<UserCredential> createAccount({
    required String email,
    required String password,
  }) async {
    return await firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await firebaseAuth.signOut();
  }

  Future<void> updateUsername({required String username}) async {
    await currentUser!.updateDisplayName(username);
  }

  Future<void> deleteAccount({
    required String email,
    required String password,
  }) async {
    AuthCredential credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );

    await currentUser!.reauthenticateWithCredential(credential);
    await currentUser!.delete();
    await firebaseAuth.signOut();
  }

  Future<void> resetPasswordFromCurrentPassword({
    required String currentPassword,
    required String newPassword,
    required String email,
  }) async {
    AuthCredential credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await currentUser!.reauthenticateWithCredential(credential);
    await currentUser!.updatePassword(newPassword);
  }

  // ===========================================================================
  //  FIREBASE <-> APP SESSION helpers (Lab 5 enhancements)
  // ===========================================================================

  // ENHANCEMENT 1/2: sign in with Firebase and store the session in
  // SharedPreferences using the SAME keys as DummyJSON, so every screen
  // keeps calling getUserData() without caring which backend was used.
  Future<Map<String, dynamic>> firebaseLogin({
    required String email,
    required String password,
  }) async {
    final credential = await signIn(email: email, password: password);
    return saveFirebaseSession(credential.user!);
  }

  // ENHANCEMENT 2: create a Firebase account + save the sign-up details.
  Future<Map<String, dynamic>> firebaseSignUp({
    required String firstName,
    required String lastName,
    required int age,
    required String contactNo,
    required String username,
    required String email,
    required String password,
  }) async {
    final credential = await createAccount(email: email, password: password);
    await updateUsername(username: username); // displayName = username

    // Firebase Auth only stores email/displayName, so the other sign-up
    // fields are kept on the device under "profile_<uid>" ...
    final details = {
      'firstName': firstName,
      'lastName': lastName,
      'age': age,
      'contactNo': contactNo,
      'username': username,
    };
    await saveProfileDetails(credential.user!.uid, details);

    // ... and (Lab 6) in Firestore: Users/{uid}
    await usersCollection.doc(credential.user!.uid).set({
      'uid': credential.user!.uid,
      'email': email,
      ...details,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await credential.user!.reload();
    return saveFirebaseSession(firebaseAuth.currentUser!);
  }

  /// Converts a Firebase [User] (+ saved sign-up details) into the app's
  /// session map and saves it.
  Future<Map<String, dynamic>> saveFirebaseSession(User user) async {
    // Lab 6: Firestore is the main source of profile details; the local
    // copy is only a fallback (e.g. offline).
    final details = {
      ...await getProfileDetails(user.uid),
      ...await _getFirestoreProfile(user.uid),
    };
    final token = await user.getIdToken() ?? '';
    final emailName = (user.email ?? '').split('@').first;

    final session = <String, dynamic>{
      'id': 0,
      'uid': user.uid,
      'loginType': model.LoginType.firebase,
      'username': user.displayName ?? details['username'] ?? emailName,
      'email': user.email ?? '',
      'firstName': details['firstName'] ?? emailName,
      'lastName': details['lastName'] ?? '',
      'gender': '',
      'image': user.photoURL ?? '',
      'age': details['age'] ?? 0,
      'contactNo': details['contactNo'] ?? '',
      'accessToken': token,
      'refreshToken': user.refreshToken ?? '',
    };
    await saveUserData(session);
    data = session;

    // Lab 6: make sure this account has a Users/{uid} document
    // (accounts created in Lab 5 did not have one yet).
    await usersCollection.doc(user.uid).set({
      'uid': user.uid,
      'email': session['email'],
      'username': session['username'],
      'firstName': session['firstName'],
      'lastName': session['lastName'],
      'age': session['age'],
      'contactNo': session['contactNo'],
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return session;
  }

  Future<Map<String, dynamic>> _getFirestoreProfile(String uid) async {
    try {
      final doc = await usersCollection.doc(uid).get();
      final data = doc.data() ?? {};
      return {
        for (final key in [
          'firstName',
          'lastName',
          'age',
          'contactNo',
          'username',
        ])
          if (data[key] != null && data[key].toString().isNotEmpty)
            key: data[key],
      };
    } catch (_) {
      return {}; // offline / rules error -> use the local copy
    }
  }

  // ENHANCEMENT 2: Firebase token refresh — forces a fresh ID token and
  // stores it (Firebase also refreshes it automatically every hour).
  Future<void> refreshFirebaseToken() async {
    final user = currentUser;
    if (user == null) return;
    final token = await user.getIdToken(true) ?? '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accessToken', token);
    await prefs.setString('token', token);
  }

  /// Refreshes the token of whichever backend the session belongs to.
  Future<void> refreshSession() async {
    try {
      final user = await getUser();
      if (user.isFirebase) {
        await refreshFirebaseToken();
      } else {
        await refreshDummyToken();
      }
    } catch (_) {
      // Refreshing is best-effort; an old token still lets the user in.
    }
  }

  Future<void> saveProfileDetails(
    String uid,
    Map<String, dynamic> details,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getProfileDetails(uid);
    await prefs.setString('profile_$uid', jsonEncode({...current, ...details}));
  }

  Future<Map<String, dynamic>> getProfileDetails(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('profile_$uid');
    if (raw == null) return {};
    return Map<String, dynamic>.from(jsonDecode(raw));
  }

  // ENHANCEMENT 3: profile actions that work for BOTH login types.
  Future<void> changeUsername(String newUsername) async {
    final user = await getUser();
    if (user.isFirebase) {
      await updateUsername(username: newUsername);
      await saveProfileDetails(user.uid, {'username': newUsername});
      await usersCollection.doc(user.uid).update({'username': newUsername});
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('username', newUsername);
    } else {
      await updateDummyUser(user.id, {'username': newUsername});
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = await getUser();
    if (user.isFirebase) {
      await resetPasswordFromCurrentPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        email: user.email,
      );
    } else {
      await updateDummyUser(user.id, {'password': newPassword});
    }
  }

  Future<void> removeAccount({required String password}) async {
    final user = await getUser();
    if (user.isFirebase) {
      final uid = user.uid;
      // Lab 6: verify the password first, then remove the Users/{uid} doc
      // while still signed in, then delete the Auth account.
      await currentUser!.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: user.email, password: password),
      );
      await usersCollection.doc(uid).delete(); // Lab 6: leave the chat list
      await deleteAccount(email: user.email, password: password);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('profile_$uid');
      await logout();
    } else {
      await deleteDummyUser(user.id);
    }
  }
}

/// Turns FirebaseAuthException codes into messages for the UI.
String authErrorMessage(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'weak-password':
        return 'Password is too weak.';
      case 'requires-recent-login':
        return 'Please log in again and retry.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
      case 'network-request-failed':
        return 'No internet connection.';
      default:
        return e.message ?? e.code;
    }
  }
  return e.toString().replaceFirst('Exception: ', '');
}
