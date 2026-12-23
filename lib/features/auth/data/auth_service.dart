import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// AuthService mengelola autentikasi Google melalui Firebase Authentication.
/// Mendukung mode Guest-First (aplikasi tetap berjalan tanpa login).
class AuthService {
  static const String _webServerClientId =
      '899698863765-5nl33hnljkjtakprcrjp0f80gn1umv04.apps.googleusercontent.com';

  final bool firebaseAvailable;
  bool _googleSignInInitialized = false;

  AuthService({required this.firebaseAvailable});

  FirebaseAuth? get _auth => firebaseAvailable ? FirebaseAuth.instance : null;

  User? get currentUser => _auth?.currentUser;

  Stream<User?> get authStateChanges {
    if (_auth == null) return const Stream<User?>.empty();
    return _auth!.authStateChanges();
  }

  Future<void> _ensureGoogleSignInInitialized() async {
    if (_googleSignInInitialized || kIsWeb) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _webServerClientId,
    );
    _googleSignInInitialized = true;
  }

  /// Login menggunakan akun Google (1-klik).
  /// Mengembalikan [User] jika berhasil, atau `null` jika dibatalkan pengguna.
  Future<User?> signInWithGoogle() async {
    final auth = _auth;
    if (auth == null) {
      throw AuthServiceException(
        'Firebase belum aktif di platform ini. Silakan jalankan di Android untuk Login Google.',
      );
    }

    try {
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.addScope('email');
        provider.addScope('profile');
        final userCred = await auth.signInWithPopup(provider);
        return userCred.user;
      }

      await _ensureGoogleSignInInitialized();

      final GoogleSignInAccount account =
          await GoogleSignIn.instance.authenticate();

      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw AuthServiceException(
          'Gagal mendapatkan token autentikasi Google. Pastikan SHA-1 dan Google Sign-In sudah aktif.',
        );
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );

      final UserCredential userCred =
          await auth.signInWithCredential(credential);
      return userCred.user;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      throw AuthServiceException(
        'Login Google gagal (${e.code.name}): ${e.description ?? 'Silakan coba lagi.'}',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthServiceException(_mapFirebaseError(e));
    } catch (e) {
      if (e is AuthServiceException) rethrow;
      throw AuthServiceException('Terjadi kesalahan saat login: $e');
    }
  }

  /// Logout dari Firebase dan sesi Google lokal tanpa menghapus data cloud.
  Future<void> signOut() async {
    if (_auth == null) return;
    try {
      await _auth!.signOut();
      if (!kIsWeb && _googleSignInInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } catch (e) {
      debugPrint('AuthService.signOut warning: $e');
    }
  }

  /// Hapus akun Firebase Auth secara permanen (kebutuhan kebijakan Play Store).
  /// Jika sesi sudah lama, otomatis meminta re-autentikasi Google.
  Future<void> deleteAccount() async {
    final user = _auth?.currentUser;
    if (user == null) return;
    try {
      await user.delete();
      if (!kIsWeb && _googleSignInInitialized) {
        await GoogleSignIn.instance.signOut();
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        final reauthed = await signInWithGoogle();
        if (reauthed != null) {
          await reauthed.delete();
          if (!kIsWeb && _googleSignInInitialized) {
            await GoogleSignIn.instance.signOut();
          }
          return;
        }
        throw AuthServiceException(
          'Silakan masuk ulang dengan Google terlebih dahulu untuk menghapus akun.',
        );
      }
      throw AuthServiceException(_mapFirebaseError(e));
    }
  }

  String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'network-request-failed':
        return 'Tidak ada koneksi internet. Periksa jaringan Anda dan coba lagi.';
      case 'account-exists-with-different-credential':
        return 'Akun ini sudah terdaftar dengan metode login lain.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'operation-not-allowed':
        return 'Login Google belum diaktifkan di Firebase Console.';
      default:
        return e.message ?? 'Autentikasi gagal (${e.code}).';
    }
  }
}

class AuthServiceException implements Exception {
  final String message;
  AuthServiceException(this.message);

  @override
  String toString() => message;
}
