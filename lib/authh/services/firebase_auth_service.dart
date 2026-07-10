import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/auth_user.dart';

class FirebaseAuthService {
  static final FirebaseAuthService _instance = FirebaseAuthService._internal();
  factory FirebaseAuthService() => _instance;
  FirebaseAuthService._internal();

  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);

  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  User? get currentUser => _firebaseAuth.currentUser;
  bool get isAuthenticated => currentUser != null;

  //add this
  bool isRegistering = false;

  // ===== EMAIL & PASSWORD AUTHENTICATION =====
  Future<AuthUser> registerWithEmail({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      isRegistering = true;
      UserCredential userCredential = await _firebaseAuth
          .createUserWithEmailAndPassword(email: email, password: password);

      User user = userCredential.user!;

      if (displayName != null && displayName.trim().isNotEmpty) {
        await user.updateDisplayName(displayName.trim());
        await user.reload();
        user = _firebaseAuth.currentUser!;
      }

      await user.sendEmailVerification();
      // Save user locally
      await _saveUserLocally(email, user.uid);
      // IMPORTANT: Logout after registration
      await _firebaseAuth.signOut();

      isRegistering = false;

      return AuthUser(
        uid: user.uid,
        email: user.email ?? email,
        displayName: user.displayName ?? displayName ?? 'User',
        photoURL: user.photoURL,
        phoneNumber: user.phoneNumber,
        authMethod: 'Email/Password',
        isEmailVerified: user.emailVerified,
      );
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthException(e));
    }
  }

  Future<AuthUser> loginWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential userCredential = await _firebaseAuth
          .signInWithEmailAndPassword(email: email, password: password);

      User user = userCredential.user!;
      await _saveUserLocally(email, user.uid);

      return AuthUser(
        uid: user.uid,
        email: email,
        displayName: user.displayName ?? 'User',
        photoURL: user.photoURL,
        phoneNumber: user.phoneNumber,
        authMethod: 'Email/Password',
        isEmailVerified: user.emailVerified,
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // ===== PHONE NUMBER AUTHENTICATION =====

  Future<String> sendPhoneOTP(
    String phoneNumber, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      String? verificationId;
      final Completer<String> completer = Completer<String>();

      await _firebaseAuth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: timeout,
        verificationCompleted: (PhoneAuthCredential credential) async {
          await _firebaseAuth.signInWithCredential(credential);
          if (!completer.isCompleted) {
            completer.completeError('Auto sign-in completed');
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!completer.isCompleted) {
            completer.completeError(_handleAuthException(e));
          }
        },
        codeSent: (String verId, int? resendToken) {
          verificationId = verId;
          if (!completer.isCompleted) {
            completer.complete(verificationId);
          }
        },
        codeAutoRetrievalTimeout: (String verId) {
          verificationId = verId;
          if (!completer.isCompleted && verificationId != null) {
            completer.complete(verificationId);
          }
        },
      );

      return await completer.future;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw Exception('Phone OTP Error: $e');
    }
  }

  Future<AuthUser> verifyPhoneOTP({
    required String phoneNumber,
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode,
      );

      UserCredential userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
      User user = userCredential.user!;

      await _saveUserLocally(phoneNumber, user.uid);

      return AuthUser(
        uid: user.uid,
        email: user.email ?? 'Not provided',
        displayName: user.displayName ?? 'Phone User',
        photoURL: user.photoURL,
        phoneNumber: phoneNumber,
        authMethod: 'Phone OTP',
        isEmailVerified: false,
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // ===== GOOGLE SIGN-IN =====

  Future<AuthUser> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        throw Exception('Google Sign-In cancelled by user');
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      UserCredential userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
      User user = userCredential.user!;

      await _saveUserLocally(googleUser.email, user.uid);

      return AuthUser(
        uid: user.uid,
        email: user.email ?? googleUser.email,
        displayName:
            user.displayName ?? googleUser.displayName ?? 'Google User',
        photoURL: user.photoURL ?? googleUser.photoUrl,
        phoneNumber: user.phoneNumber,
        authMethod: 'Google Sign-In',
        isEmailVerified: user.emailVerified,
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw Exception('Google Sign-In error: $e');
    }
  }

  // ===== GENERAL AUTH METHODS =====
  AuthUser? getCurrentUserDetails() {
    final user = _firebaseAuth.currentUser;

    if (user == null) return null;

    return AuthUser(
      uid: user.uid,
      email: user.email ?? '',
      displayName:
          (user.displayName != null && user.displayName!.trim().isNotEmpty)
          ? user.displayName!
          : 'User',
      photoURL: user.photoURL,
      phoneNumber: user.phoneNumber,
      authMethod: _getAuthMethod(user),
      isEmailVerified: user.emailVerified,
    );
  }

  Future<void> sendEmailVerification() async {
    try {
      User? user = currentUser;
      if (user == null) throw Exception('No user authenticated');
      if (!user.emailVerified) await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  bool isEmailVerified() => currentUser?.emailVerified ?? false;

  Future<void> updateProfile({String? displayName, String? photoURL}) async {
    try {
      User? user = currentUser;
      if (user == null) throw Exception('No user authenticated');
      if (displayName != null) await user.updateDisplayName(displayName);
      if (photoURL != null) await user.updatePhotoURL(photoURL);
      await user.reload();
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> logout() async {
    try {
      await _firebaseAuth.signOut();
      await _googleSignIn.signOut();
      await _clearUserLocally();
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  Future<void> deleteAccount({String? password}) async {
    try {
      User? user = currentUser;
      if (user == null) throw Exception('No user authenticated');

      if (password != null && user.email != null) {
        final credential = EmailAuthProvider.credential(
          email: user.email!,
          password: password,
        );
        await user.reauthenticateWithCredential(credential);
      }

      await user.delete();
      await _clearUserLocally();
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    }
  }

  // ===== PRIVATE HELPERS =====

  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'User not found. Please register first.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'Email already registered.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'invalid-email':
        return 'Invalid email format.';
      case 'too-many-requests':
        return 'Too many attempts. Try later.';
      case 'invalid-phone-number':
        return 'Invalid phone number format.';
      case 'invalid-verification-code':
        return 'Invalid OTP code.';
      case 'session-expired':
        return 'Session expired. Request OTP again.';
      default:
        return 'Error: ${e.message}';
    }
  }

  String _getAuthMethod(User user) {
    for (var provider in user.providerData) {
      if (provider.providerId == 'google.com') return 'Google Sign-In';
      if (provider.providerId == 'phone') return 'Phone OTP';
      if (provider.providerId == 'password') return 'Email/Password';
    }
    return 'Unknown';
  }

  Future<void> _saveUserLocally(String identifier, String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_user_email', identifier);
      await prefs.setString('user_uid', uid);
      await prefs.setString(
        'login_timestamp',
        DateTime.now().toIso8601String(),
      );
    } catch (e) {
      print('Error saving user: $e');
    }
  }

  Future<void> _clearUserLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_user_email');
      await prefs.remove('user_uid');
      await prefs.remove('login_timestamp');
    } catch (e) {
      print('Error clearing user: $e');
    }
  }

  Future<String?> getLastLoggedInUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('last_user_email');
    } catch (e) {
      return null;
    }
  }
}
