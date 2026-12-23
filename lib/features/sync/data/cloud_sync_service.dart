import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apk_myplant/database/app_database.dart';

/// CloudSyncService mengelola sinkronisasi Offline-First antara Drift SQLite dan Cloud Firestore.
///
/// Seluruh data cloud terisolasi mutlak di bawah `users/{uid}/...`:
/// - `users/{uid}` (profil + gamifikasi: totalXp, currentLevel, currentStreak, bestStreak)
/// - `users/{uid}/categories/{id}`
/// - `users/{uid}/tasks/{id}` (termasuk `isDraft`)
/// - `users/{uid}/subtasks/{id}`
/// - `users/{uid}/daily_records/{dateStr}`
/// - `users/{uid}/xp_transactions/{id}`
class CloudSyncService {
  static const String guestUid = 'guest';

  final AppDatabase _db;
  final bool firebaseAvailable;

  String? _activeSyncUid;
  bool _isSyncing = false;

  CloudSyncService(this._db, {required this.firebaseAvailable});

  FirebaseFirestore? get _firestore =>
      firebaseAvailable ? FirebaseFirestore.instance : null;

  bool get isSyncing => _isSyncing;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore!.collection('users').doc(uid);

  /// Hentikan / batalkan konteks sinkronisasi akun sebelumnya saat logout atau ganti akun.
  void detachUser() {
    _activeSyncUid = null;
  }

  /// Cek apakah akun [uid] sudah memiliki data tersimpan di Cloud Firestore.
  Future<bool> hasCloudData(String uid) async {
    if (_firestore == null || uid == guestUid) return false;
    try {
      final doc = await _userDoc(uid).get();
      if (doc.exists && (doc.data()?['hasInitialized'] == true)) {
        return true;
      }
      final tasksSnap = await _userDoc(uid).collection('tasks').limit(1).get();
      return tasksSnap.docs.isNotEmpty;
    } catch (e) {
      debugPrint('CloudSyncService.hasCloudData error: $e');
      return false;
    }
  }

  /// Menangani alur login Google (Opsi B: Guest-First):
  /// - Jika akun Google SUDAH punya data di cloud -> pulihkan data cloud ke Drift lokal.
  /// - Jika akun Google BELUM punya data di cloud -> klaim data Guest lokal (jika ada)
  ///   ke [uid] dan unggah seluruhnya ke Firestore.
  Future<void> onUserSignedIn({
    required String uid,
    required String displayName,
    String? email,
    String? photoUrl,
  }) async {
    if (_firestore == null || uid == guestUid) return;
    _activeSyncUid = uid;
    _isSyncing = true;

    try {
      final existsInCloud = await hasCloudData(uid);
      if (_activeSyncUid != uid) return;

      if (existsInCloud) {
        // Akun lama: pulihkan data cloud ke lokal tanpa menimpa cloud dengan DB kosong
        await pullCloudDataToLocal(uid);
        // Perbarui metadata profil terbaru (nama/email/foto) tanpa mereset XP/streak
        await _userDoc(uid).set({
          'name': displayName,
          'email': email,
          'photoUrl': photoUrl,
          'lastLoginAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else {
        // Akun baru (Opsi B): klaim data Guest lokal ke UID baru lalu unggah ke cloud
        await _claimGuestLocalDataToUid(uid);
        await uploadAllLocalData(
          uid: uid,
          displayName: displayName,
          email: email,
          photoUrl: photoUrl,
        );
      }
    } catch (e) {
      debugPrint('CloudSyncService.onUserSignedIn error: $e');
      rethrow;
    } finally {
      _isSyncing = false;
    }
  }

  /// Memindahkan data lokal milik `'guest'` menjadi milik [uid] untuk akun Google baru (Opsi B).
  Future<void> _claimGuestLocalDataToUid(String uid) async {
    await _db.transaction(() async {
      await (_db.update(_db.taskLists)
            ..where((c) => c.userId.equals(guestUid)))
          .write(TaskListsCompanion(userId: Value(uid)));

      await (_db.update(_db.tasks)..where((t) => t.userId.equals(guestUid)))
          .write(TasksCompanion(userId: Value(uid)));

      await (_db.update(_db.subtasks)..where((s) => s.userId.equals(guestUid)))
          .write(SubtasksCompanion(userId: Value(uid)));

      await (_db.update(_db.xpTransactions)
            ..where((x) => x.userId.equals(guestUid)))
          .write(XpTransactionsCompanion(userId: Value(uid)));

      // Pindahkan UserProgress guest/default ke uid baru
      final guestProgress = await (_db.select(_db.userProgress)
            ..where((p) => p.id.isIn([guestUid, 'user-default'])))
          .get();
      if (guestProgress.isNotEmpty) {
        final gp = guestProgress.first;
        await _db.into(_db.userProgress).insertOnConflictUpdate(
              UserProgressCompanion.insert(
                id: Value(uid),
                totalXp: Value(gp.totalXp),
                currentLevel: Value(gp.currentLevel),
                currentStreak: Value(gp.currentStreak),
                bestStreak: Value(gp.bestStreak),
                lastEvaluatedDate: Value(gp.lastEvaluatedDate),
                updatedAt: Value(DateTime.now()),
              ),
            );
      }

      // Pindahkan pilihan avatar guest ke uid baru (Opsi B)
      final prefs = await SharedPreferences.getInstance();
      final guestAvatar = prefs.getString('avatar_id_$guestUid');
      if (guestAvatar != null && guestAvatar.isNotEmpty) {
        await prefs.setString('avatar_id_$uid', guestAvatar);
      }

      // Pindahkan DailyRecords guest ke key ber-prefix uid
      final guestRecords = await (_db.select(_db.dailyRecords)
            ..where((r) => r.userId.equals(guestUid)))
          .get();
      for (final rec in guestRecords) {
        final dateOnly = _extractDateOnly(rec.localDate);
        await _db.into(_db.dailyRecords).insertOnConflictUpdate(
              DailyRecordsCompanion.insert(
                localDate: dailyRecordKey(uid, dateOnly),
                userId: Value(uid),
                eligibleTaskCount: Value(rec.eligibleTaskCount),
                completedEligibleCount: Value(rec.completedEligibleCount),
                completionPercentage: Value(rec.completionPercentage),
                targetMet: Value(rec.targetMet),
                streakValueAtEod: Value(rec.streakValueAtEod),
                createdAt: Value(rec.createdAt),
                updatedAt: Value(rec.updatedAt),
              ),
            );
      }
    });
  }

  /// Mengunggah seluruh data lokal milik [uid] ke Cloud Firestore.
  Future<void> uploadAllLocalData({
    required String uid,
    String? displayName,
    String? email,
    String? photoUrl,
  }) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;

    final userRef = _userDoc(uid);

    // 1. User profile & gamification
    final progress = await (_db.select(_db.userProgress)
          ..where((p) => p.id.equals(uid)))
        .getSingleOrNull();
    final prefs = await SharedPreferences.getInstance();
    final localAvatarId = prefs.getString('avatar_id_$uid');

    await userRef.set({
      'uid': uid,
      if (displayName != null) 'name': displayName,
      if (email != null) 'email': email,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'avatarId': localAvatarId,
      'totalXp': progress?.totalXp ?? 0,
      'currentLevel': progress?.currentLevel ?? 1,
      'currentStreak': progress?.currentStreak ?? 0,
      'bestStreak': progress?.bestStreak ?? 0,
      'lastEvaluatedDate':
          (progress?.lastEvaluatedDate ?? DateTime.now()).toIso8601String(),
      'updatedAt': DateTime.now().toIso8601String(),
      'hasInitialized': true,
    }, SetOptions(merge: true));

    // 2. Categories
    final categories = await (_db.select(_db.taskLists)
          ..where((c) => c.userId.equals(uid)))
        .get();
    for (final cat in categories) {
      if (_activeSyncUid != null && _activeSyncUid != uid) return;
      await pushCategory(uid, cat);
    }

    // 3. Tasks & Drafts
    final tasks = await (_db.select(_db.tasks)
          ..where((t) => t.userId.equals(uid)))
        .get();
    for (final task in tasks) {
      if (_activeSyncUid != null && _activeSyncUid != uid) return;
      await pushTask(uid, task);
    }

    // 4. Subtasks
    final subtasks = await (_db.select(_db.subtasks)
          ..where((s) => s.userId.equals(uid)))
        .get();
    for (final sub in subtasks) {
      if (_activeSyncUid != null && _activeSyncUid != uid) return;
      await pushSubtask(uid, sub);
    }

    // 5. Daily records
    final records = await (_db.select(_db.dailyRecords)
          ..where((r) => r.userId.equals(uid)))
        .get();
    for (final rec in records) {
      if (_activeSyncUid != null && _activeSyncUid != uid) return;
      await pushDailyRecord(uid, rec);
    }

    // 6. XP transactions
    final xpList = await (_db.select(_db.xpTransactions)
          ..where((x) => x.userId.equals(uid)))
        .get();
    for (final tx in xpList) {
      if (_activeSyncUid != null && _activeSyncUid != uid) return;
      await pushXpTransaction(uid, tx);
    }
  }

  /// Memulihkan seluruh data dari Cloud Firestore ke Drift SQLite untuk [uid].
  Future<void> pullCloudDataToLocal(String uid) async {
    if (_firestore == null || uid == guestUid) return;
    final userRef = _userDoc(uid);

    // 1. Profile & gamification
    final userDoc = await userRef.get();
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    if (userDoc.exists && userDoc.data() != null) {
      final data = userDoc.data()!;
      final cloudAvatarId = data['avatarId']?.toString();
      final prefs = await SharedPreferences.getInstance();
      if (cloudAvatarId != null && cloudAvatarId.isNotEmpty) {
        await prefs.setString('avatar_id_$uid', cloudAvatarId);
      } else {
        await prefs.remove('avatar_id_$uid');
      }
      await _db.into(_db.userProgress).insertOnConflictUpdate(
            UserProgressCompanion.insert(
              id: Value(uid),
              totalXp: Value((data['totalXp'] as num?)?.toInt() ?? 0),
              currentLevel: Value((data['currentLevel'] as num?)?.toInt() ?? 1),
              currentStreak:
                  Value((data['currentStreak'] as num?)?.toInt() ?? 0),
              bestStreak: Value((data['bestStreak'] as num?)?.toInt() ?? 0),
              lastEvaluatedDate: Value(
                DateTime.tryParse(data['lastEvaluatedDate']?.toString() ?? '') ??
                    DateTime.now(),
              ),
              updatedAt: Value(
                DateTime.tryParse(data['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
    }

    // 2. Categories
    final catSnap = await userRef.collection('categories').get();
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    for (final doc in catSnap.docs) {
      final d = doc.data();
      final cloudUpdated =
          DateTime.tryParse(d['updatedAt']?.toString() ?? '') ?? DateTime.now();
      final local = await (_db.select(_db.taskLists)
            ..where((c) => c.id.equals(doc.id)))
          .getSingleOrNull();
      if (local != null && local.updatedAt.isAfter(cloudUpdated)) continue;

      await _db.into(_db.taskLists).insertOnConflictUpdate(
            TaskListsCompanion.insert(
              id: Value(doc.id),
              userId: Value(uid),
              name: d['name']?.toString() ?? 'Umum',
              colorHex: Value(d['colorHex']?.toString() ?? '#42BCEB'),
              iconName: Value(d['iconName']?.toString()),
              sortOrder: Value((d['sortOrder'] as num?)?.toInt() ?? 0),
              isDeleted: Value(d['isDeleted'] == true),
              createdAt: Value(
                DateTime.tryParse(d['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
              updatedAt: Value(cloudUpdated),
            ),
          );
    }

    // 3. Tasks & Drafts
    final taskSnap = await userRef.collection('tasks').get();
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    for (final doc in taskSnap.docs) {
      final d = doc.data();
      final cloudUpdated =
          DateTime.tryParse(d['updatedAt']?.toString() ?? '') ?? DateTime.now();
      final local = await (_db.select(_db.tasks)
            ..where((t) => t.id.equals(doc.id)))
          .getSingleOrNull();
      if (local != null && local.updatedAt.isAfter(cloudUpdated)) continue;

      await _db.into(_db.tasks).insertOnConflictUpdate(
            TasksCompanion.insert(
              id: Value(doc.id),
              userId: Value(uid),
              isDraft: Value(d['isDraft'] == true),
              title: d['title']?.toString() ?? 'Tanpa Judul',
              description: Value(d['description']?.toString()),
              listId: d['listId']?.toString() ?? 'default-list',
              scheduledDate: d['scheduledDate']?.toString() ??
                  DateTime.now().toIso8601String().split('T').first,
              scheduledTime: Value(d['scheduledTime']?.toString()),
              priority: Value(d['priority']?.toString() ?? 'medium'),
              isStarred: Value(d['isStarred'] == true),
              status: Value(d['status']?.toString() ?? 'pending'),
              recurrenceRule: Value(d['recurrenceRule']?.toString()),
              parentTaskId: Value(d['parentTaskId']?.toString()),
              isDeleted: Value(d['isDeleted'] == true),
              createdAt: Value(
                DateTime.tryParse(d['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
              updatedAt: Value(cloudUpdated),
              completedAt: Value(
                d['completedAt'] != null
                    ? DateTime.tryParse(d['completedAt'].toString())
                    : null,
              ),
            ),
          );
    }

    // 4. Subtasks
    final subSnap = await userRef.collection('subtasks').get();
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    for (final doc in subSnap.docs) {
      final d = doc.data();
      final cloudUpdated =
          DateTime.tryParse(d['updatedAt']?.toString() ?? '') ?? DateTime.now();
      final local = await (_db.select(_db.subtasks)
            ..where((s) => s.id.equals(doc.id)))
          .getSingleOrNull();
      if (local != null && local.updatedAt.isAfter(cloudUpdated)) continue;

      await _db.into(_db.subtasks).insertOnConflictUpdate(
            SubtasksCompanion.insert(
              id: Value(doc.id),
              userId: Value(uid),
              taskId: d['taskId']?.toString() ?? '',
              title: d['title']?.toString() ?? '',
              isCompleted: Value(d['isCompleted'] == true),
              sortOrder: Value((d['sortOrder'] as num?)?.toInt() ?? 0),
              isDeleted: Value(d['isDeleted'] == true),
              createdAt: Value(
                DateTime.tryParse(d['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
              updatedAt: Value(cloudUpdated),
              completedAt: Value(
                d['completedAt'] != null
                    ? DateTime.tryParse(d['completedAt'].toString())
                    : null,
              ),
            ),
          );
    }

    // 5. Daily records
    final recSnap = await userRef.collection('daily_records').get();
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    for (final doc in recSnap.docs) {
      final d = doc.data();
      final dateOnly = _extractDateOnly(doc.id);
      await _db.into(_db.dailyRecords).insertOnConflictUpdate(
            DailyRecordsCompanion.insert(
              localDate: dailyRecordKey(uid, dateOnly),
              userId: Value(uid),
              eligibleTaskCount:
                  Value((d['eligibleTaskCount'] as num?)?.toInt() ?? 0),
              completedEligibleCount:
                  Value((d['completedEligibleCount'] as num?)?.toInt() ?? 0),
              completionPercentage:
                  Value((d['completionPercentage'] as num?)?.toDouble() ?? 0.0),
              targetMet: Value(d['targetMet'] == true),
              streakValueAtEod:
                  Value((d['streakValueAtEod'] as num?)?.toInt() ?? 0),
              createdAt: Value(
                DateTime.tryParse(d['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
              updatedAt: Value(
                DateTime.tryParse(d['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
    }

    // 6. XP transactions
    final xpSnap = await userRef.collection('xp_transactions').get();
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    for (final doc in xpSnap.docs) {
      final d = doc.data();
      await _db.into(_db.xpTransactions).insertOnConflictUpdate(
            XpTransactionsCompanion.insert(
              id: Value(doc.id),
              userId: Value(uid),
              occurrenceId: Value(d['occurrenceId']?.toString()),
              taskId: Value(d['taskId']?.toString()),
              xpAmount: (d['xpAmount'] as num?)?.toInt() ?? 0,
              reason: d['reason']?.toString() ?? 'task_completed',
              description: Value(d['description']?.toString()),
              transactedAt: Value(
                DateTime.tryParse(d['transactedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            ),
          );
    }
  }

  /// Sinkronisasi dua arah aman (pull terbaru lalu push perubahan lokal yang lebih baru).
  Future<void> syncNow(String uid) async {
    if (_firestore == null || uid == guestUid || _isSyncing) return;
    _activeSyncUid = uid;
    _isSyncing = true;
    try {
      await pullCloudDataToLocal(uid);
      if (_activeSyncUid != uid) return;
      await uploadAllLocalData(uid: uid);
    } catch (e) {
      debugPrint('CloudSyncService.syncNow error: $e');
      rethrow;
    } finally {
      _isSyncing = false;
    }
  }

  /// Bersihkan ruang kerja lokal milik akun [uid] saat logout.
  /// TIDAK menghapus data di Cloud Firestore dan TIDAK menghapus arsip `'guest'`.
  Future<void> clearLocalUserData(String uid) async {
    if (uid == guestUid) return;
    detachUser();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('avatar_id_$uid');
    await _db.transaction(() async {
      await (_db.delete(_db.subtasks)..where((s) => s.userId.equals(uid))).go();
      await (_db.delete(_db.tasks)..where((t) => t.userId.equals(uid))).go();
      await (_db.delete(_db.taskLists)..where((c) => c.userId.equals(uid)))
          .go();
      await (_db.delete(_db.dailyRecords)..where((r) => r.userId.equals(uid)))
          .go();
      await (_db.delete(_db.xpTransactions)
            ..where((x) => x.userId.equals(uid)))
          .go();
      await (_db.delete(_db.userProgress)..where((p) => p.id.equals(uid))).go();
    });
  }

  /// Hapus seluruh data cloud Firestore milik [uid] dan data lokalnya.
  Future<void> deleteAllCloudUserData(String uid) async {
    if (_firestore != null && uid != guestUid) {
      final userRef = _userDoc(uid);
      const subcollections = [
        'tasks',
        'subtasks',
        'categories',
        'daily_records',
        'xp_transactions',
      ];
      for (final col in subcollections) {
        final snap = await userRef.collection(col).get();
        for (final doc in snap.docs) {
          await doc.reference.delete();
        }
      }
      await userRef.delete();
    }
    await clearLocalUserData(uid);
  }

  // ─── Single-item safe cloud push helpers (offline-tolerant) ───

  Future<void> pushTask(String uid, Task task) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      await _userDoc(uid).collection('tasks').doc(task.id).set({
        'id': task.id,
        'title': task.title,
        'description': task.description,
        'listId': task.listId,
        'scheduledDate': task.scheduledDate,
        'scheduledTime': task.scheduledTime,
        'priority': task.priority,
        'isStarred': task.isStarred,
        'status': task.status,
        'isDraft': task.isDraft,
        'recurrenceRule': task.recurrenceRule,
        'parentTaskId': task.parentTaskId,
        'isDeleted': task.isDeleted,
        'createdAt': task.createdAt.toIso8601String(),
        'updatedAt': task.updatedAt.toIso8601String(),
        'completedAt': task.completedAt?.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushTask queued/offline: $e');
    }
  }

  Future<void> pushSubtask(String uid, Subtask sub) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      await _userDoc(uid).collection('subtasks').doc(sub.id).set({
        'id': sub.id,
        'taskId': sub.taskId,
        'title': sub.title,
        'isCompleted': sub.isCompleted,
        'sortOrder': sub.sortOrder,
        'isDeleted': sub.isDeleted,
        'createdAt': sub.createdAt.toIso8601String(),
        'updatedAt': sub.updatedAt.toIso8601String(),
        'completedAt': sub.completedAt?.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushSubtask queued/offline: $e');
    }
  }

  Future<void> pushCategory(String uid, TaskList cat) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      await _userDoc(uid).collection('categories').doc(cat.id).set({
        'id': cat.id,
        'name': cat.name,
        'colorHex': cat.colorHex,
        'iconName': cat.iconName,
        'sortOrder': cat.sortOrder,
        'isDeleted': cat.isDeleted,
        'createdAt': cat.createdAt.toIso8601String(),
        'updatedAt': cat.updatedAt.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushCategory queued/offline: $e');
    }
  }

  Future<void> pushAvatarId(String uid, String? avatarId) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      await _userDoc(uid).set({
        'avatarId': avatarId,
        'updatedAt': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushAvatarId queued/offline: $e');
    }
  }

  Future<void> pushUserProgress(String uid, UserProgressData progress) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      await _userDoc(uid).set({
        'totalXp': progress.totalXp,
        'currentLevel': progress.currentLevel,
        'currentStreak': progress.currentStreak,
        'bestStreak': progress.bestStreak,
        'lastEvaluatedDate': progress.lastEvaluatedDate.toIso8601String(),
        'updatedAt': progress.updatedAt.toIso8601String(),
        'hasInitialized': true,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushUserProgress queued/offline: $e');
    }
  }

  Future<void> pushDailyRecord(String uid, DailyRecord rec) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      final dateOnly = _extractDateOnly(rec.localDate);
      await _userDoc(uid).collection('daily_records').doc(dateOnly).set({
        'localDate': dateOnly,
        'eligibleTaskCount': rec.eligibleTaskCount,
        'completedEligibleCount': rec.completedEligibleCount,
        'completionPercentage': rec.completionPercentage,
        'targetMet': rec.targetMet,
        'streakValueAtEod': rec.streakValueAtEod,
        'createdAt': rec.createdAt.toIso8601String(),
        'updatedAt': rec.updatedAt.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushDailyRecord queued/offline: $e');
    }
  }

  Future<void> pushXpTransaction(String uid, XpTransaction tx) async {
    if (_firestore == null || uid == guestUid) return;
    if (_activeSyncUid != null && _activeSyncUid != uid) return;
    try {
      await _userDoc(uid).collection('xp_transactions').doc(tx.id).set({
        'id': tx.id,
        'occurrenceId': tx.occurrenceId,
        'taskId': tx.taskId,
        'xpAmount': tx.xpAmount,
        'reason': tx.reason,
        'description': tx.description,
        'transactedAt': tx.transactedAt.toIso8601String(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('CloudSyncService.pushXpTransaction queued/offline: $e');
    }
  }

  /// Helper untuk key DailyRecord di SQLite agar tidak bentrok antar UID.
  static String dailyRecordKey(String uid, String dateStr) {
    if (uid == guestUid) return dateStr;
    return '$uid::$dateStr';
  }

  static String _extractDateOnly(String key) {
    if (key.contains('::')) return key.split('::').last;
    return key;
  }
}
