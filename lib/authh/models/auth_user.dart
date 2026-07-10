class AuthUser {
  final String uid;
  final String email;
  final String displayName;
  final String? photoURL;
  final String? phoneNumber;
  final String authMethod;
  final bool isEmailVerified;

  AuthUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoURL,
    this.phoneNumber,
    required this.authMethod,
    required this.isEmailVerified,
  });

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'email': email,
    'displayName': displayName,
    'photoURL': photoURL,
    'phoneNumber': phoneNumber,
    'authMethod': authMethod,
    'isEmailVerified': isEmailVerified,
  };

  factory AuthUser.fromJson(Map<String, dynamic> json) =>
      AuthUser(
    uid: json['uid'] as String,
    email: json['email'] as String,
    displayName: json['displayName'] as String,
    photoURL: json['photoURL'] as String?,
    phoneNumber: json['phoneNumber'] as String?,
    authMethod: json['authMethod'] as String,
    isEmailVerified: json['isEmailVerified']
    as bool? ?? false,
  );

  @override
  String toString() =>
      'AuthUser(uid: $uid, email: $email, '
          'displayName: $displayName, '
          'authMethod: $authMethod)';
}
