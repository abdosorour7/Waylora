import 'package:get/get.dart';
import 'package:waylora/services/network_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'user_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final UserService _userService = UserService();
  final NetworkService _networkService = Get.find<NetworkService>();
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;

  late final Future<void> _googleSignInInitialization = _googleSignIn
      .initialize();

  Stream<User?> get authStateChanges {
    return _auth.authStateChanges();
  }

  // Register
  Future<UserCredential> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    try {
      await _requireInternet();
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      try {
        await _userService.createUserProfile(
          uid: credential.user!.uid,
          firstName: firstName,
          lastName: lastName,
          email: email,
        );
      } catch (e) {
        try {
          await credential.user!.delete();
        } catch (_) {
          // Account deletion failed
        }

        throw Exception(
          'Could not create your user profile. Please try again.',
        );
      }

      await credential.user!.sendEmailVerification();

      return credential;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
          throw Exception('This email is already registered.');

        case 'weak-password':
          throw Exception('Password is too weak.');

        case 'invalid-email':
          throw Exception('Please enter a valid email.');

        case 'operation-not-allowed':
          throw Exception('Email and password registration is disabled.');

        case 'too-many-requests':
          throw Exception('Too many attempts. Please try again later.');

        case 'network-request-failed':
          throw Exception('Please check your internet connection.');

        default:
          rethrow;
      }
    }
  }

  // Resend Email Verification
  Future<void> resendEmailVerification() async {
    await _requireInternet();
    User? user = _auth.currentUser;

    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Check Email Verification
  Future<bool> checkEmailVerification() async {
    await _requireInternet();
    User? user = _auth.currentUser;

    if (user == null) {
      return false;
    }

    await user.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  // Login
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    try {
      await _requireInternet();
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      await credential.user!.reload();
      User? user = _auth.currentUser;

      if (user == null || !user.emailVerified) {
        await _auth.signOut();
        throw FirebaseAuthException(
          code: 'email-not-verified',
          message: 'Please verify your email before logging in.',
        );
      }
      return credential;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          throw Exception('Invalid email or password');

        case 'invalid-email':
          throw Exception('Please enter a valid email.');

        case 'email-not-verified':
          throw Exception('Please verify your email before logging in.');

        case 'too-many-requests':
          throw Exception('Too many attempts. Please try again later.');

        case 'network-request-failed':
          throw Exception('Please check your internet connection.');

        default:
          rethrow;
      }
    }
  }

  // Google Sign-in
  Future<UserCredential> signInWithGoogle() async {
    try {
      await _requireInternet();
      await _googleSignInInitialization;

      final GoogleSignInAccount googleUser = await _googleSignIn.authenticate();

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(
        credential,
      );

      final user = userCredential.user;

      if (user != null) {
        await _userService.createGoogleUserProfile(
          uid: user.uid,
          displayName: googleUser.displayName ?? '',
          email: googleUser.email,
        );
      }

      return userCredential;
    } on GoogleSignInException {
      rethrow;
    }
  }

  // Guest Sign-in
  Future<UserCredential> signInAsGuest() async {
    await _requireInternet();
    return await _auth.signInAnonymously();
  }

  // Reset password
  Future<void> resetPassword({required String email}) async {
    try {
      await _requireInternet();
      final actionCodeSettings = ActionCodeSettings(
        url: 'https://waylora-4a845.web.app/reset-success',
        handleCodeInApp: false,
        androidPackageName: 'com.example.waylora',
        androidInstallApp: false,
      );

      await _auth.sendPasswordResetEmail(
        email: email,
        actionCodeSettings: actionCodeSettings,
      );
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'invalid-email':
          throw Exception('Please enter a valid email.');

        case 'user-not-found':
          throw Exception('No account found with this email.');

        case 'missing-email':
          throw Exception('Please enter your email.');

        case 'too-many-requests':
          throw Exception('Too many attempts. Please try again later.');

        case 'network-request-failed':
          throw Exception('Please check your internet connection.');

        default:
          rethrow;
      }
    }
  }

  // Logout
  Future<void> logout() async {
    await _googleSignInInitialization;
    await _googleSignIn.signOut();
    await _auth.signOut();
  }

  Future<void> _requireInternet() async {
    final connected = await _networkService.checkConnection();

    if (!connected) {
      throw FirebaseAuthException(
        code: 'network-request-failed',
        message: 'Please check your internet connection.',
      );
    }
  }
}
