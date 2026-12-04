// User model.
// Lab 4: mirrors POST https://dummyjson.com/auth/login
// Lab 5: extended with Firebase fields (uid, loginType) and the extra
//        sign-up fields (age, contactNo).
class User {
  final int id; // DummyJSON id (0 for Firebase accounts)
  final String uid; // Firebase Auth uid ('' for DummyJSON accounts)
  final String loginType; // 'dummyjson' or 'firebase'
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String gender;
  final String image;
  final int age;
  final String contactNo;
  final String accessToken;
  final String refreshToken;

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.gender,
    required this.image,
    required this.accessToken,
    required this.refreshToken,
    this.uid = '',
    this.loginType = LoginType.dummyJson,
    this.age = 0,
    this.contactNo = '',
  });

  bool get isFirebase => loginType == LoginType.firebase;

  /// "Emily Johnson" (falls back to the username if no names are saved).
  String get fullName {
    final name = '$firstName $lastName'.trim();
    return name.isEmpty ? username : name;
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num?)?.toInt() ?? 0,
      uid: json['uid'] ?? '',
      loginType: json['loginType'] ?? LoginType.dummyJson,
      username: json['username'] ?? '',
      email: json['email'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      gender: json['gender'] ?? '',
      image: json['image'] ?? '',
      age: (json['age'] as num?)?.toInt() ?? 0,
      contactNo: json['contactNo'] ?? json['phone'] ?? '',
      // Older DummyJSON versions return "token" instead of "accessToken".
      accessToken: json['accessToken'] ?? json['token'] ?? '',
      refreshToken: json['refreshToken'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'uid': uid,
      'loginType': loginType,
      'username': username,
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'gender': gender,
      'image': image,
      'age': age,
      'contactNo': contactNo,
      'accessToken': accessToken,
      'refreshToken': refreshToken,
    };
  }
}

/// Which backend the current session came from.
class LoginType {
  static const String dummyJson = 'dummyjson';
  static const String firebase = 'firebase';
}
