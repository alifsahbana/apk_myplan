import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../data/auth_service.dart';
import '../../sync/data/cloud_sync_service.dart';

/// AuthProvider mengelola state autentikasi (Guest vs Akun Google) dan sinkronisasi cloud.
class AuthProvider extends ChangeNotifier {
  final AuthService _authService;
  final CloudSyncService _syncService;
  final Future<void> Function({
    required String uid,
    required String displayName,
    String? email,
    String? photoUrl,
    required bool isGuest,
  })? onUserSessionChanged;

  User? _firebaseUser;
  bool _isLoading = false;
  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String? _errorMessage;
  StreamSubscription<User?>? _authSub;

  AuthProvider({
    required AuthService authService,
    required CloudSyncService syncService,
    this.onUserSessionChanged,
  })  : _authService = authService,
        _syncService = syncService {
    _firebaseUser = _authService.currentUser;
    _authSub = _authService.authStateChanges.listen(_handleAuthStateChange);
  }

  User? get firebaseUser => _firebaseUser;
  bool get isSignedIn => _firebaseUser != null;
  bool get isGuest => _firebaseUser == null;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get errorMessage => _errorMessage;
  bool get firebaseAvailable => _authService.firebaseAvailable;

  String get currentUid => _firebaseUser?.uid ?? CloudSyncService.guestUid;
  String get displayName =>
      (_firebaseUser?.displayName?.trim().isNotEmpty == true)
          ? _firebaseUser!.displayName!.trim()
          : 'Pengguna MyPlan';
  String? get email => _firebaseUser?.email;
  String? get photoUrl => _firebaseUser?.photoURL;

  Future<void> _handleAuthStateChange(User? user) async {
    final previousUid = _firebaseUser?.uid;
    _firebaseUser = user;
    notifyListeners();

    if (user != null && user.uid != previousUid) {
      await _syncAndNotify(user);
    }
  }

  /// Dipanggil saat aplikasi pertama dibuka jika sesi Google masih aktif.
  Future<void> initializeSession() async {
    final user = _authService.currentUser;
    if (user != null) {
      _firebaseUser = user;
      await _syncAndNotify(user);
    } else {
      await onUserSessionChanged?.call(
        uid: CloudSyncService.guestUid,
        displayName: 'Tamu',
        email: null,
        photoUrl: null,
        isGuest: true,
      );
    }
  }

  /// Login dengan Google (1-klik).
  Future<bool> signInWithGoogle() async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authService.signInWithGoogle();
      if (user == null) {
        _isLoading = false;
        notifyListeners();
        return false;
      }

      _firebaseUser = user;
      await _syncAndNotify(user);
      return true;
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Gagal masuk dengan Google: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Sinkronisasi manual / ulang ketika internet kembali tersedia.
  Future<bool> syncNow() async {
    final user = _firebaseUser;
    if (user == null || _isSyncing) return false;
    _isSyncing = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _syncService.syncNow(user.uid);
      _lastSyncedAt = DateTime.now();
      await onUserSessionChanged?.call(
        uid: user.uid,
        displayName: displayName,
        email: user.email,
        photoUrl: user.photoURL,
        isGuest: false,
      );
      return true;
    } catch (e) {
      _errorMessage = 'Sinkronisasi tertunda (periksa koneksi internet).';
      return false;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Logout: hentikan sync, bersihkan ruang kerja lokal akun ini, kembali ke mode Guest.
  /// Data di Cloud Firestore tetap aman dan bisa dipulihkan kapan saja saat login ulang.
  Future<void> signOut() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final oldUid = _firebaseUser?.uid;
    try {
      _syncService.detachUser();
      await _authService.signOut();
      if (oldUid != null) {
        await _syncService.clearLocalUserData(oldUid);
      }
      _firebaseUser = null;
      _lastSyncedAt = null;

      await onUserSessionChanged?.call(
        uid: CloudSyncService.guestUid,
        displayName: 'Tamu',
        email: null,
        photoUrl: null,
        isGuest: true,
      );
    } catch (e) {
      _errorMessage = 'Gagal keluar dari akun: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Hapus akun dan seluruh data cloud & lokal akun ini secara permanen.
  Future<bool> deleteAccount() async {
    final user = _firebaseUser;
    if (user == null || _isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final uid = user.uid;
    try {
      _syncService.detachUser();
      await _syncService.deleteAllCloudUserData(uid);
      await _authService.deleteAccount();
      _firebaseUser = null;
      _lastSyncedAt = null;

      await onUserSessionChanged?.call(
        uid: CloudSyncService.guestUid,
        displayName: 'Tamu',
        email: null,
        photoUrl: null,
        isGuest: true,
      );
      return true;
    } on AuthServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Gagal menghapus akun: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _syncAndNotify(User user) async {
    _isSyncing = true;
    notifyListeners();
    try {
      await _syncService.onUserSignedIn(
        uid: user.uid,
        displayName: displayName,
        email: user.email,
        photoUrl: user.photoURL,
      );
      _lastSyncedAt = DateTime.now();
    } catch (e) {
      debugPrint('AuthProvider sync warning (offline fallback): $e');
    } finally {
      _isSyncing = false;
      notifyListeners();
    }

    await onUserSessionChanged?.call(
      uid: user.uid,
      displayName: displayName,
      email: user.email,
      photoUrl: user.photoURL,
      isGuest: false,
    );
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
