import 'package:flutter/material.dart';
import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:apk_myplant/core/services/notification_service.dart';
import 'package:apk_myplant/database/app_database.dart';
import 'package:apk_myplant/features/gamification/domain/gamification_service.dart';
import 'package:apk_myplant/features/sync/data/cloud_sync_service.dart';
import 'package:apk_myplant/features/tasks/data/task_repository.dart';
import '../models/models.dart';

/// TaskProvider - State Management terintegrasi dengan AppDatabase (Drift SQLite),
/// GamificationService (XP, Level, Streak 70%, Achievements), dan CloudSyncService (Firestore).
/// Sesuai PRD FR-02 (CRUD Tasks), FR-14 (Offline-first Persistence), FR-15-17 (Gamification).
class TaskProvider extends ChangeNotifier {
  final AppDatabase? _database;
  final GamificationService? _gamificationService;
  final CloudSyncService? _syncService;

  String _activeUid = CloudSyncService.guestUid;
  late UserModel _currentUser;
  final List<TaskModel> _tasks = [];
  final List<TaskModel> _drafts = [];
  final List<CategoryModel> _categories = [];
  String _selectedCategoryFilter = 'all'; // 'all' or category id (e.g. 'cat-kuliah')
  String _selectedEnergyFilter = 'all'; // 'all', 'high', 'medium', 'chill'
  String _searchQuery = '';
  DailyRecord? _todayRecord;

  String get activeUid => _activeUid;
  UserModel get currentUser => _currentUser;
  List<TaskModel> get tasks => List.unmodifiable(_tasks);
  List<TaskModel> get drafts => List.unmodifiable(_drafts);
  List<CategoryModel> get categories => List.unmodifiable(_categories);
  String get selectedCategoryFilter => _selectedCategoryFilter;
  String get selectedEnergyFilter => _selectedEnergyFilter;
  String get selectedFilter => _selectedEnergyFilter; // Backwards compatibility
  String get searchQuery => _searchQuery;
  DailyRecord? get todayRecord => _todayRecord;

  // Statistik keterlambatan dan penyelesaian
  int get completedOnTimeCount => _tasks.where((t) => t.isCompletedOnTime).length;
  int get completedLateCount => _tasks.where((t) => t.isCompletedLate).length;
  int get pendingLateCount => _tasks.where((t) => !t.isCompleted && t.isLate).length;
  int get pendingApproachingDeadlineCount => _tasks.where((t) => t.isApproachingDeadline).length;

  TaskProvider({
    AppDatabase? database,
    GamificationService? gamificationService,
    CloudSyncService? syncService,
  })  : _database = database,
        _gamificationService = gamificationService,
        _syncService = syncService {
    _currentUser = UserModel(
      uid: CloudSyncService.guestUid,
      name: 'Tamu',
      isGuest: true,
      streakCount: 0,
      plantLevel: 1,
      totalXp: 0,
      currentLevel: 1,
    );
    _initData();
  }

  /// Dipanggil saat sesi autentikasi berubah (Guest <-> Akun Google) atau setelah sync.
  Future<void> setActiveUserSession({
    required String uid,
    required String displayName,
    String? email,
    String? photoUrl,
    required bool isGuest,
  }) async {
    _activeUid = uid;
    _gamificationService?.setActiveUser(uid);
    _currentUser = UserModel(
      uid: uid,
      name: displayName,
      email: email,
      photoUrl: photoUrl,
      isGuest: isGuest,
      streakCount: 0,
      plantLevel: 1,
      totalXp: 0,
      currentLevel: 1,
    );
    _selectedCategoryFilter = 'all';
    _selectedEnergyFilter = 'all';
    _tasks.clear();
    _drafts.clear();
    _categories.clear();
    notifyListeners();

    await _initData();
  }

  /// Ubah avatar profil pengguna (disimpan di lokal & disinkronkan ke Cloud Firestore)
  Future<void> updateAvatar(String? avatarId) async {
    _currentUser.avatarId = avatarId;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'avatar_id_$_activeUid';
      if (avatarId == null || avatarId.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, avatarId);
      }
      await _syncService?.pushAvatarId(_activeUid, avatarId);
    } catch (e) {
      debugPrint('Error saving avatar: $e');
    }
  }

  void setCategoryFilter(String categoryId) {
    _selectedCategoryFilter = categoryId;
    notifyListeners();
  }

  void setEnergyFilter(String energy) {
    _selectedEnergyFilter = energy;
    notifyListeners();
  }

  void setFilter(String filter) {
    setEnergyFilter(filter);
  }

  void setSearchQuery(String query) {
    _searchQuery = query.trim();
    notifyListeners();
  }

  /// Evaluasi filter dengan logika AND: Kategori AND Tingkat Energi AND Pencarian
  bool matchesFilter(TaskModel t) {
    final matchesCat = _selectedCategoryFilter == 'all' || t.listId == _selectedCategoryFilter;
    final matchesEnergy = _selectedEnergyFilter == 'all' ||
        (_selectedEnergyFilter == 'high' && t.energyLevel == EnergyLevel.high) ||
        (_selectedEnergyFilter == 'medium' && t.energyLevel == EnergyLevel.medium) ||
        (_selectedEnergyFilter == 'chill' && t.energyLevel == EnergyLevel.chill);
    final q = _searchQuery.toLowerCase();
    final matchesSearch = q.isEmpty ||
        t.title.toLowerCase().contains(q) ||
        t.notes.toLowerCase().contains(q) ||
        t.categoryName.toLowerCase().contains(q);
    return matchesCat && matchesEnergy && matchesSearch;
  }

  List<TaskModel> get filteredTasks {
    return _tasks.where(matchesFilter).toList();
  }

  List<TaskModel> get todayTasks {
    final now = DateTime.now();
    return _tasks.where((t) {
      return t.date.year == now.year &&
          t.date.month == now.month &&
          t.date.day == now.day;
    }).toList();
  }

  // ─── Tiga Kelompok Tugas Beranda Sesuai Spesifikasi Deadline ───

  /// 1. TERLAMBAT: Tugas belum selesai yang deadline-nya sudah terlewati
  List<TaskModel> get overdueTasks {
    final now = DateTime.now();
    final list = _tasks.where((t) => !t.isCompleted && now.isAfter(t.scheduledDateTime)).toList();
    list.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    return list;
  }

  List<TaskModel> get filteredOverdueTasks {
    return overdueTasks.where(matchesFilter).toList();
  }

  /// 2. HARI INI: Tugas belum selesai yang deadline-nya hari ini dan belum terlewati
  List<TaskModel> get todayPendingTasks {
    final now = DateTime.now();
    final list = _tasks.where((t) {
      final isToday = t.date.year == now.year && t.date.month == now.month && t.date.day == now.day;
      return !t.isCompleted && isToday && !now.isAfter(t.scheduledDateTime);
    }).toList();
    list.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    return list;
  }

  List<TaskModel> get filteredTodayPendingTasks {
    return todayPendingTasks.where(matchesFilter).toList();
  }

  /// 3. AKAN DATANG: Tugas belum selesai dengan deadline di tanggal mendatang
  List<TaskModel> get upcomingTasks {
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final list = _tasks.where((t) {
      final taskDate = DateTime(t.date.year, t.date.month, t.date.day);
      return !t.isCompleted && taskDate.isAfter(todayDate);
    }).toList();
    list.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    return list;
  }

  List<TaskModel> get filteredUpcomingTasks {
    return upcomingTasks.where(matchesFilter).toList();
  }

  /// Tugas yang sudah selesai
  List<TaskModel> get completedTasks {
    return _tasks.where((t) => t.isCompleted).toList();
  }

  List<TaskModel> get filteredCompletedTasks {
    return completedTasks.where(matchesFilter).toList();
  }

  int get totalTasksCount => _tasks.length;
  int get highFocusTasksCount =>
      _tasks.where((t) => t.energyLevel == EnergyLevel.high).length;
  int get mediumFocusTasksCount =>
      _tasks.where((t) => t.energyLevel == EnergyLevel.medium).length;
  int get chillTasksCount =>
      _tasks.where((t) => t.energyLevel == EnergyLevel.chill).length;

  int get completedTodayCount {
    return todayTasks.where((t) => t.isCompleted).length;
  }

  double get todayCompletionRate {
    if (todayTasks.isEmpty) return 0.0;
    return completedTodayCount / todayTasks.length;
  }

  /// Inisialisasi kategori dari SQLite
  Future<void> _initCategories() async {
    final db = _database;
    if (db == null) {
      _categories.clear();
      _categories.addAll([
        CategoryModel(id: 'default-list', name: 'Umum', colorHex: '#42BCEB', iconName: 'checklist_rtl', sortOrder: 0),
        CategoryModel(id: 'cat-kuliah', name: 'Kuliah', colorHex: '#087FA8', iconName: 'school', sortOrder: 1),
        CategoryModel(id: 'cat-pribadi', name: 'Pribadi', colorHex: '#16865C', iconName: 'person', sortOrder: 2),
        CategoryModel(id: 'cat-kerja', name: 'Kerja', colorHex: '#D49A24', iconName: 'work', sortOrder: 3),
        CategoryModel(id: 'cat-olahraga', name: 'Olahraga', colorHex: '#F28C45', iconName: 'fitness_center', sortOrder: 4),
      ]);
      return;
    }

    final lists = await (db.select(db.taskLists)
          ..where((t) => t.userId.equals(_activeUid))
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();

    if (lists.isEmpty) {
      final defaultCats = [
        {'id': 'default-list', 'name': 'Umum', 'color': '#42BCEB', 'icon': 'checklist_rtl', 'order': 0},
        {'id': 'cat-kuliah', 'name': 'Kuliah', 'color': '#087FA8', 'icon': 'school', 'order': 1},
        {'id': 'cat-pribadi', 'name': 'Pribadi', 'color': '#16865C', 'icon': 'person', 'order': 2},
        {'id': 'cat-kerja', 'name': 'Kerja', 'color': '#D49A24', 'icon': 'work', 'order': 3},
        {'id': 'cat-olahraga', 'name': 'Olahraga', 'color': '#F28C45', 'icon': 'fitness_center', 'order': 4},
      ];

      for (final c in defaultCats) {
        final catId = _activeUid == CloudSyncService.guestUid
            ? c['id'] as String
            : '${_activeUid}_${c['id']}';
        await db.into(db.taskLists).insertOnConflictUpdate(
          TaskListsCompanion.insert(
            id: Value(catId),
            userId: Value(_activeUid),
            name: c['name'] as String,
            colorHex: Value(c['color'] as String),
            iconName: Value(c['icon'] as String?),
            sortOrder: Value(c['order'] as int),
          ),
        );
      }

      final seeded = await (db.select(db.taskLists)
            ..where((t) => t.userId.equals(_activeUid))
            ..where((t) => t.isDeleted.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
      _categories.clear();
      for (final l in seeded) {
        _categories.add(CategoryModel(
          id: l.id,
          name: l.name,
          colorHex: l.colorHex,
          iconName: l.iconName,
          sortOrder: l.sortOrder,
        ));
      }
    } else {
      _categories.clear();
      for (final l in lists) {
        _categories.add(CategoryModel(
          id: l.id,
          name: l.name,
          colorHex: l.colorHex,
          iconName: l.iconName,
          sortOrder: l.sortOrder,
        ));
      }
    }
  }

  /// Cek apakah nama kategori sudah digunakan (case-insensitive)
  bool isCategoryNameDuplicate(String name, {String? excludeId}) {
    final trimmed = name.trim().toLowerCase();
    return _categories.any((c) => (excludeId == null || c.id != excludeId) && c.name.trim().toLowerCase() == trimmed);
  }

  /// Tambah kategori kustom baru (cegah kosong & duplikat)
  Future<bool> addCategory(String name, {String colorHex = '#42BCEB', String? iconName}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || isCategoryNameDuplicate(trimmed)) {
      return false;
    }

    final catId = 'cat_${DateTime.now().millisecondsSinceEpoch}';
    final newCat = CategoryModel(
      id: catId,
      name: trimmed,
      colorHex: colorHex,
      iconName: iconName,
      sortOrder: _categories.length,
    );

    _categories.add(newCat);
    notifyListeners();

    final db = _database;
    if (db != null) {
      try {
        await db.into(db.taskLists).insert(
          TaskListsCompanion.insert(
            id: Value(catId),
            userId: Value(_activeUid),
            name: trimmed,
            colorHex: Value(colorHex),
            iconName: Value(iconName),
            sortOrder: Value(newCat.sortOrder),
          ),
        );
        await _syncCategoryById(catId);
      } catch (e) {
        debugPrint('Error inserting category: $e');
      }
    }
    return true;
  }

  /// Ubah nama & warna kategori (cegah kosong & duplikat)
  Future<bool> updateCategory(String id, String newName, String newColorHex) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || isCategoryNameDuplicate(trimmed, excludeId: id)) {
      return false;
    }

    final idx = _categories.indexWhere((c) => c.id == id);
    if (idx == -1) return false;

    _categories[idx].name = trimmed;
    _categories[idx].colorHex = newColorHex;

    for (final task in _tasks) {
      if (task.listId == id) {
        task.categoryName = trimmed;
        task.categoryColor = newColorHex;
      }
    }
    notifyListeners();

    final db = _database;
    if (db != null) {
      try {
        await (db.update(db.taskLists)..where((t) => t.id.equals(id))).write(
          TaskListsCompanion(
            name: Value(trimmed),
            colorHex: Value(newColorHex),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncCategoryById(id);
      } catch (e) {
        debugPrint('Error updating category: $e');
      }
    }
    return true;
  }

  /// Hapus kategori secara aman (tugas lama dialihkan ke 'Umum')
  Future<void> deleteCategory(String id) async {
    if (id == 'default-list') return; // Kategori default tidak boleh dihapus

    // Reset pilihan filter kategori ke Semua secara aman jika kategori terpilih dihapus
    if (_selectedCategoryFilter == id) {
      _selectedCategoryFilter = 'all';
    }

    final idx = _categories.indexWhere((c) => c.id == id);
    if (idx == -1) return;

    _categories.removeAt(idx);

    final defaultCat = _categories.firstWhere(
      (c) => c.id == 'default-list',
      orElse: () => CategoryModel(id: 'default-list', name: 'Umum', colorHex: '#42BCEB'),
    );

    for (final task in _tasks) {
      if (task.listId == id) {
        task.listId = defaultCat.id;
        task.categoryName = defaultCat.name;
        task.categoryColor = defaultCat.colorHex;
      }
    }
    notifyListeners();

    final db = _database;
    if (db != null) {
      try {
        // Soft-delete kategori
        await (db.update(db.taskLists)..where((t) => t.id.equals(id))).write(
          TaskListsCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncCategoryById(id);

        // Alihkan semua tugas di database ke default-list agar tidak hilang
        await (db.update(db.tasks)
              ..where((t) => t.userId.equals(_activeUid))
              ..where((t) => t.listId.equals(id)))
            .write(
          TasksCompanion(
            listId: Value(defaultCat.id),
            updatedAt: Value(DateTime.now()),
          ),
        );
      } catch (e) {
        debugPrint('Error deleting category: $e');
      }
    }
  }

  /// Inisialisasi data dari SQLite
  Future<void> _initData() async {
    if (_database == null) {
      await _initCategories();
      _initFallbackData();
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      _currentUser.avatarId = prefs.getString('avatar_id_$_activeUid');

      await _initCategories();

      // Baca tugas & draft milik UID aktif dari SQLite
      final dbTasks = await (_database.select(_database.tasks)
            ..where((t) => t.userId.equals(_activeUid))
            ..where((t) => t.isDeleted.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();

      if (dbTasks.isEmpty && _activeUid == CloudSyncService.guestUid) {
        // First run di mode Guest: seed contoh tugas awal agar bisa langsung dicoba
        await _seedInitialTasks();
      } else {
        await _loadTasksFromDb(dbTasks);
      }

      // Muat profil gamifikasi
      if (_gamificationService != null) {
        final progress = await _gamificationService.getUserProgress();
        _currentUser.streakCount = progress.currentStreak;
        _currentUser.totalXp = progress.totalXp;
        _currentUser.currentLevel = progress.currentLevel;
        _currentUser.plantLevel = progress.currentLevel;

        final todayStr = TaskRepository.formatDate(DateTime.now());
        _todayRecord = await _gamificationService.updateDailyRecord(todayStr);
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error loading from database: $e');
      _initFallbackData();
    }
  }

  Future<void> _loadTasksFromDb(List<Task> dbTasks) async {
    final db = _database;
    if (db == null) return;
    _tasks.clear();
    _drafts.clear();

    for (final dbTask in dbTasks) {
      // Ambil subtasks dari SQLite
      final dbSubtasks = await (db.select(db.subtasks)
            ..where((s) => s.taskId.equals(dbTask.id))
            ..where((s) => s.isDeleted.equals(false))
            ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
          .get();

      final date = DateTime.tryParse(dbTask.scheduledDate) ?? DateTime.now();
      TimeOfDay? time;
      if (dbTask.scheduledTime != null) {
        final parts = dbTask.scheduledTime!.split(':');
        if (parts.length >= 2) {
          time = TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 0,
            minute: int.tryParse(parts[1]) ?? 0,
          );
        }
      }

      EnergyLevel energy = EnergyLevel.medium;
      if (dbTask.priority == 'high') energy = EnergyLevel.high;
      if (dbTask.priority == 'low') energy = EnergyLevel.chill;

      final cat = _categories.firstWhere(
        (c) => c.id == dbTask.listId,
        orElse: () => _categories.firstWhere(
          (c) => c.id == 'default-list' || c.id.endsWith('_default-list'),
          orElse: () => CategoryModel(id: 'default-list', name: 'Umum', colorHex: '#42BCEB'),
        ),
      );

      final model = TaskModel(
        taskId: dbTask.id,
        userId: dbTask.userId,
        title: dbTask.title,
        energyLevel: energy,
        date: date,
        isCompleted: dbTask.status == 'completed',
        notes: dbTask.description ?? '',
        startTime: time,
        durationMinutes: 45,
        listId: dbTask.listId,
        categoryName: cat.name,
        categoryColor: cat.colorHex,
        completedAt: dbTask.completedAt,
        isDraft: dbTask.isDraft,
        recurrenceRule: dbTask.recurrenceRule,
        subtasks: dbSubtasks
            .map((s) => SubTaskModel(
                  subtaskId: s.id,
                  taskId: s.taskId,
                  title: s.title,
                  isCompleted: s.isCompleted,
                ))
            .toList(),
      );

      if (dbTask.isDraft) {
        _drafts.add(model);
      } else {
        _tasks.add(model);
      }
    }
  }


  /// Seed initial tasks in Indonesian (sesuai ui_1_referensi Stitch)
  Future<void> _seedInitialTasks() async {
    final today = DateTime.now();
    final todayStr = TaskRepository.formatDate(today);

    final initialTasks = [
      {
        'id': 't1',
        'title': 'Menulis bab 2 skripsi',
        'desc': 'Tinjauan pustaka dan perbandingan algoritma machine learning',
        'priority': 'high',
        'time': '09:00',
        'listId': 'cat-kuliah',
        'completed': false,
        'subtasks': [
          'Cari 5 jurnal terindeks Scopus',
          'Tulis kerangka teori bab 2',
          'Review sitasi Mendeley',
          'Kirim draft awal ke co-promotor',
        ],
        'subtasksDone': [true, true, false, false],
      },
      {
        'id': 't2',
        'title': 'Balas email dosen pembimbing',
        'desc': 'Konfirmasi jadwal bimbingan revisi proposal skripsi',
        'priority': 'low',
        'time': '10:00',
        'listId': 'cat-kuliah',
        'completed': false,
        'subtasks': [
          'Lampirkan revisi bab 1',
          'Ajukan slot waktu Jumat pagi',
        ],
        'subtasksDone': [true, false],
      },
      {
        'id': 't3',
        'title': 'Rangkum jurnal riset AI',
        'desc': 'Analisis metode evaluasi dan benchmarking performa',
        'priority': 'high',
        'time': '13:30',
        'listId': 'cat-kuliah',
        'completed': false,
        'subtasks': [
          'Baca bab methodology',
          'Ekstrak grafik akurasi',
          'Buat summary 1 halaman',
        ],
        'subtasksDone': [false, false, false],
      },
      {
        'id': 't4',
        'title': 'Olahraga pagi 20 menit',
        'desc': 'Jogging ringan dan peregangan',
        'priority': 'low',
        'time': '06:30',
        'listId': 'cat-olahraga',
        'completed': true,
        'subtasks': <String>[],
        'subtasksDone': <bool>[],
      },
    ];

    final db = _database;
    if (db == null) {
      _initFallbackData();
      return;
    }

    for (final item in initialTasks) {
      final taskId = item['id'] as String;
      final completed = item['completed'] as bool;
      final listId = (item['listId'] as String?) ?? 'default-list';

      await db.into(db.tasks).insertOnConflictUpdate(
        TasksCompanion.insert(
          id: Value(taskId),
          userId: Value(_activeUid),
          isDraft: const Value(false),
          title: item['title'] as String,
          description: Value(item['desc'] as String),
          listId: listId,
          scheduledDate: todayStr,
          scheduledTime: Value(item['time'] as String),
          priority: Value(item['priority'] as String),
          status: Value(completed ? 'completed' : 'pending'),
          completedAt: completed ? Value(DateTime.now().subtract(const Duration(hours: 1))) : const Value(null),
        ),
      );

      final subtitles = item['subtasks'] as List<String>;
      final subDone = item['subtasksDone'] as List<bool>;
      for (int i = 0; i < subtitles.length; i++) {
        await db.into(db.subtasks).insertOnConflictUpdate(
          SubtasksCompanion.insert(
            id: Value('st_${taskId}_$i'),
            userId: Value(_activeUid),
            taskId: taskId,
            title: subtitles[i],
            isCompleted: Value(subDone[i]),
            sortOrder: Value(i),
          ),
        );
      }
    }

    final dbTasks = await (db.select(db.tasks)
          ..where((t) => t.userId.equals(_activeUid))
          ..where((t) => t.isDeleted.equals(false)))
        .get();
    await _loadTasksFromDb(dbTasks);
  }

  void _initFallbackData() {
    final today = DateTime.now();
    _tasks.addAll([
      TaskModel(
        taskId: 't1',
        userId: 'user_001',
        title: 'Menulis bab 2 skripsi',
        energyLevel: EnergyLevel.high,
        date: today,
        isCompleted: false,
        startTime: const TimeOfDay(hour: 9, minute: 0),
        listId: 'cat-kuliah',
        categoryName: 'Kuliah',
        categoryColor: '#087FA8',
        subtasks: [
          SubTaskModel(subtaskId: 's1', taskId: 't1', title: 'Cari 5 jurnal terindeks Scopus', isCompleted: true),
          SubTaskModel(subtaskId: 's2', taskId: 't1', title: 'Tulis kerangka teori bab 2', isCompleted: true),
          SubTaskModel(subtaskId: 's3', taskId: 't1', title: 'Review sitasi Mendeley', isCompleted: false),
          SubTaskModel(subtaskId: 's4', taskId: 't1', title: 'Kirim draft ke co-promotor', isCompleted: false),
        ],
      ),
      TaskModel(
        taskId: 't2',
        userId: 'user_001',
        title: 'Balas email dosen pembimbing',
        energyLevel: EnergyLevel.chill,
        date: today,
        isCompleted: false,
        startTime: const TimeOfDay(hour: 10, minute: 0),
        listId: 'cat-kuliah',
        categoryName: 'Kuliah',
        categoryColor: '#087FA8',
      ),
      TaskModel(
        taskId: 't3',
        userId: 'user_001',
        title: 'Rangkum jurnal riset AI',
        energyLevel: EnergyLevel.high,
        date: today,
        isCompleted: false,
        startTime: const TimeOfDay(hour: 13, minute: 30),
        listId: 'cat-kuliah',
        categoryName: 'Kuliah',
        categoryColor: '#087FA8',
      ),
      TaskModel(
        taskId: 't4',
        userId: 'user_001',
        title: 'Olahraga pagi 20 menit',
        energyLevel: EnergyLevel.chill,
        date: today,
        isCompleted: true,
        startTime: const TimeOfDay(hour: 6, minute: 30),
        listId: 'cat-olahraga',
        categoryName: 'Olahraga',
        categoryColor: '#F28C45',
        completedAt: today.subtract(const Duration(hours: 1)),
      ),
    ]);
  }

  /// Tambah tugas baru atau draft ke SQLite & sinkronkan ke Firestore
  Future<void> addTask(TaskModel task) async {
    if (task.isDraft) {
      _drafts.insert(0, task);
    } else {
      _tasks.insert(0, task);
    }
    notifyListeners();

    if (_database != null) {
      try {
        final dateStr = TaskRepository.formatDate(task.date);
        String? timeStr;
        if (task.startTime != null) {
          timeStr = '${task.startTime!.hour.toString().padLeft(2, '0')}:${task.startTime!.minute.toString().padLeft(2, '0')}';
        }

        String priority = 'medium';
        if (task.energyLevel == EnergyLevel.high) priority = 'high';
        if (task.energyLevel == EnergyLevel.chill) priority = 'low';

        await _database.into(_database.tasks).insertOnConflictUpdate(
          TasksCompanion.insert(
            id: Value(task.taskId),
            userId: Value(_activeUid),
            isDraft: Value(task.isDraft),
            title: task.title,
            description: Value(task.notes),
            listId: task.listId,
            scheduledDate: dateStr,
            scheduledTime: Value(timeStr),
            priority: Value(priority),
            status: Value(task.isCompleted ? 'completed' : 'pending'),
            recurrenceRule: Value(task.recurrenceRule),
            completedAt: Value(task.completedAt),
          ),
        );
        await _syncTaskById(task.taskId);
        await NotificationService.instance.scheduleTaskReminder(task);

        for (int i = 0; i < task.subtasks.length; i++) {
          final s = task.subtasks[i];
          await _database.into(_database.subtasks).insertOnConflictUpdate(
            SubtasksCompanion.insert(
              id: Value(s.subtaskId),
              userId: Value(_activeUid),
              taskId: task.taskId,
              title: s.title,
              isCompleted: Value(s.isCompleted),
              sortOrder: Value(i),
            ),
          );
          await _syncSubtaskById(s.subtaskId);
        }

        if (!task.isDraft && _gamificationService != null) {
          _todayRecord = await _gamificationService.updateDailyRecord(dateStr);
          final progress = await _gamificationService.getUserProgress();
          _currentUser.streakCount = progress.currentStreak;
          await _syncGamification(progress, _todayRecord);
          notifyListeners();
        }
      } catch (e) {
        debugPrint('Error inserting task: $e');
      }
    }
  }

  /// Publikasikan draft menjadi tugas aktif
  Future<void> publishDraft(String taskId) async {
    final idx = _drafts.indexWhere((d) => d.taskId == taskId);
    if (idx == -1) return;

    final draft = _drafts.removeAt(idx);
    draft.isDraft = false;
    _tasks.insert(0, draft);
    notifyListeners();

    if (_database != null) {
      try {
        await (_database.update(_database.tasks)..where((t) => t.id.equals(taskId))).write(
          TasksCompanion(
            isDraft: const Value(false),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncTaskById(taskId);

        if (_gamificationService != null) {
          final dateStr = TaskRepository.formatDate(draft.date);
          _todayRecord = await _gamificationService.updateDailyRecord(dateStr);
          final progress = await _gamificationService.getUserProgress();
          _currentUser.streakCount = progress.currentStreak;
          await _syncGamification(progress, _todayRecord);
          notifyListeners();
        }
      } catch (e) {
        debugPrint('Error publishing draft: $e');
      }
    }
  }

  /// Hapus draft (soft-delete + sinkronkan ke cloud)
  Future<void> deleteDraft(String taskId) async {
    final idx = _drafts.indexWhere((d) => d.taskId == taskId);
    if (idx == -1) return;
    _drafts.removeAt(idx);
    notifyListeners();

    if (_database != null) {
      try {
        await (_database.update(_database.tasks)..where((t) => t.id.equals(taskId))).write(
          TasksCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncTaskById(taskId);
      } catch (e) {
        debugPrint('Error deleting draft: $e');
      }
    }
  }

  /// Hapus tugas (soft-delete)
  Future<void> deleteTask(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.taskId == taskId);
    if (idx != -1) {
      final task = _tasks.removeAt(idx);
      notifyListeners();

      if (_database != null) {
        try {
          await (_database.update(_database.tasks)..where((t) => t.id.equals(taskId))).write(
            TasksCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(DateTime.now()),
            ),
          );
          await _syncTaskById(taskId);
          await NotificationService.instance.cancelTaskReminder(taskId);

          if (_gamificationService != null) {
            final dateStr = TaskRepository.formatDate(task.date);
            _todayRecord = await _gamificationService.updateDailyRecord(dateStr);
            final progress = await _gamificationService.getUserProgress();
            await _syncGamification(progress, _todayRecord);
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Error deleting task: $e');
        }
      }
    }
  }

  /// Toggle status selesai tugas
  Future<void> toggleTaskCompletion(String taskId) async {
    final taskIndex = _tasks.indexWhere((t) => t.taskId == taskId);
    if (taskIndex == -1) return;

    final task = _tasks[taskIndex];
    final newCompleted = !task.isCompleted;
    task.isCompleted = newCompleted;
    task.completedAt = newCompleted ? DateTime.now() : null;

    if (newCompleted) {
      for (var s in task.subtasks) {
        s.isCompleted = true;
      }
    }
    notifyListeners();

    if (_database != null) {
      try {
        final newStatus = newCompleted ? 'completed' : 'pending';
        final completedAt = newCompleted ? Value(DateTime.now()) : const Value<DateTime?>(null);

        await (_database.update(_database.tasks)..where((t) => t.id.equals(taskId))).write(
          TasksCompanion(
            status: Value(newStatus),
            completedAt: completedAt,
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncTaskById(taskId);
        if (newCompleted) {
          await NotificationService.instance.cancelTaskReminder(taskId);
        } else {
          await NotificationService.instance.scheduleTaskReminder(task);
        }


        if (newCompleted) {
          // Berikan XP (10 XP idempoten)
          await _gamificationService?.onTaskCompleted(taskId);

          // Jika tugas berulang ('daily' / 'weekly'), buat jadwal berikutnya secara otomatis
          if (task.recurrenceRule == 'daily' || task.recurrenceRule == 'weekly') {
            final daysToAdd = task.recurrenceRule == 'daily' ? 1 : 7;
            final nextDate = DateTime(task.date.year, task.date.month, task.date.day + daysToAdd);
            final nextTaskId = 't_${DateTime.now().millisecondsSinceEpoch}_rec';
            final nextTask = TaskModel(
              taskId: nextTaskId,
              userId: _activeUid,
              title: task.title,
              energyLevel: task.energyLevel,
              date: nextDate,
              startTime: task.startTime,
              notes: task.notes,
              listId: task.listId,
              categoryName: task.categoryName,
              categoryColor: task.categoryColor,
              recurrenceRule: task.recurrenceRule,
              subtasks: task.subtasks
                  .asMap()
                  .entries
                  .map((e) => SubTaskModel(
                        subtaskId: 'st_${nextTaskId}_${e.key}',
                        taskId: nextTaskId,
                        title: e.value.title,
                        isCompleted: false,
                      ))
                  .toList(),
            );
            await addTask(nextTask);
          }
        }

        // Update catatan streak 70%
        final dateStr = TaskRepository.formatDate(task.date);
        _todayRecord = await _gamificationService?.updateDailyRecord(dateStr);

        // Refresh profil pengguna
        if (_gamificationService != null) {
          final progress = await _gamificationService.getUserProgress();
          _currentUser.streakCount = progress.currentStreak;
          _currentUser.totalXp = progress.totalXp;
          _currentUser.currentLevel = progress.currentLevel;
          _currentUser.plantLevel = progress.currentLevel;
          await _syncGamification(progress, _todayRecord);
        }

        notifyListeners();
      } catch (e) {
        debugPrint('Error toggling task: $e');
      }
    }
  }

  /// Toggle checklist subtugas
  Future<bool> toggleSubtask(String taskId, String subtaskId) async {
    final taskIndex = _tasks.indexWhere((t) => t.taskId == taskId);
    if (taskIndex == -1) return false;

    final task = _tasks[taskIndex];
    final subtaskIndex = task.subtasks.indexWhere((s) => s.subtaskId == subtaskId);
    if (subtaskIndex == -1) return false;

    final s = task.subtasks[subtaskIndex];
    s.isCompleted = !s.isCompleted;

    final allDone = task.subtasks.isNotEmpty && task.subtasks.every((s) => s.isCompleted);
    final wasAlreadyCompleted = task.isCompleted;

    bool triggered = false;
    if (allDone && !wasAlreadyCompleted) {
      task.isCompleted = true;
      triggered = true;
      await toggleTaskCompletion(taskId);
    } else if (!allDone && wasAlreadyCompleted) {
      task.isCompleted = false;
      await toggleTaskCompletion(taskId);
    }

    notifyListeners();

    if (_database != null) {
      try {
        await (_database.update(_database.subtasks)..where((sub) => sub.id.equals(subtaskId))).write(
          SubtasksCompanion(
            isCompleted: Value(s.isCompleted),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncSubtaskById(subtaskId);
      } catch (e) {
        debugPrint('Error updating subtask: $e');
      }
    }

    return triggered;
  }

  /// Tambah subtugas
  Future<void> addSubtaskToTask(String taskId, String title) async {
    final taskIndex = _tasks.indexWhere((t) => t.taskId == taskId);
    if (taskIndex == -1) return;

    final subId = 'st_${DateTime.now().millisecondsSinceEpoch}';
    final newSub = SubTaskModel(
      subtaskId: subId,
      taskId: taskId,
      title: title,
      isCompleted: false,
    );

    _tasks[taskIndex].subtasks.add(newSub);
    _tasks[taskIndex].isCompleted = false;
    notifyListeners();

    if (_database != null) {
      try {
        await _database.into(_database.subtasks).insert(
          SubtasksCompanion.insert(
            id: Value(subId),
            userId: Value(_activeUid),
            taskId: taskId,
            title: title,
            isCompleted: const Value(false),
            sortOrder: Value(_tasks[taskIndex].subtasks.length - 1),
          ),
        );
        await _syncSubtaskById(subId);
      } catch (e) {
        debugPrint('Error adding subtask: $e');
      }
    }
  }

  /// Update detail tugas lengkap (judul, kategori, energi, tanggal, jam, pengulangan)
  Future<void> updateTaskDetails({
    required String taskId,
    required String title,
    required EnergyLevel energyLevel,
    required DateTime date,
    TimeOfDay? startTime,
    required String listId,
    required String categoryName,
    required String categoryColor,
    String? recurrenceRule,
  }) async {
    final idx = _tasks.indexWhere((t) => t.taskId == taskId);
    if (idx == -1) return;

    final task = _tasks[idx];
    task.title = title;
    task.energyLevel = energyLevel;
    task.date = date;
    task.startTime = startTime;
    task.listId = listId;
    task.categoryName = categoryName;
    task.categoryColor = categoryColor;
    task.recurrenceRule = recurrenceRule;
    notifyListeners();

    if (_database != null) {
      try {
        final dateStr = TaskRepository.formatDate(date);
        String? timeStr;
        if (startTime != null) {
          timeStr = '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
        }
        String priority = 'medium';
        if (energyLevel == EnergyLevel.high) priority = 'high';
        if (energyLevel == EnergyLevel.chill) priority = 'low';

        await (_database.update(_database.tasks)..where((t) => t.id.equals(taskId))).write(
          TasksCompanion(
            title: Value(title),
            priority: Value(priority),
            scheduledDate: Value(dateStr),
            scheduledTime: Value(timeStr),
            listId: Value(listId),
            recurrenceRule: Value(recurrenceRule),
            updatedAt: Value(DateTime.now()),
          ),
        );
        await _syncTaskById(taskId);
        await NotificationService.instance.scheduleTaskReminder(task);
      } catch (e) {
        debugPrint('Error updating task details: $e');
      }
    }
  }

  /// Update catatan tugas
  Future<void> updateTaskNotes(String taskId, String notes) async {
    final taskIndex = _tasks.indexWhere((t) => t.taskId == taskId);
    if (taskIndex != -1) {
      _tasks[taskIndex].notes = notes;
      notifyListeners();

      if (_database != null) {
        try {
          await (_database.update(_database.tasks)..where((t) => t.id.equals(taskId))).write(
            TasksCompanion(
              description: Value(notes),
              updatedAt: Value(DateTime.now()),
            ),
          );
          await _syncTaskById(taskId);
        } catch (e) {
          debugPrint('Error updating task notes: $e');
        }
      }
    }
  }

  // ─── Helper sinkronisasi ringan ke Cloud Firestore (aman saat offline) ───

  Future<void> _syncTaskById(String taskId) async {
    if (_database == null || _syncService == null || _activeUid == CloudSyncService.guestUid) return;
    final row = await (_database.select(_database.tasks)..where((t) => t.id.equals(taskId))).getSingleOrNull();
    if (row != null) {
      await _syncService.pushTask(_activeUid, row);
    }
  }

  Future<void> _syncSubtaskById(String subtaskId) async {
    if (_database == null || _syncService == null || _activeUid == CloudSyncService.guestUid) return;
    final row = await (_database.select(_database.subtasks)..where((s) => s.id.equals(subtaskId))).getSingleOrNull();
    if (row != null) {
      await _syncService.pushSubtask(_activeUid, row);
    }
  }

  Future<void> _syncCategoryById(String catId) async {
    if (_database == null || _syncService == null || _activeUid == CloudSyncService.guestUid) return;
    final row = await (_database.select(_database.taskLists)..where((c) => c.id.equals(catId))).getSingleOrNull();
    if (row != null) {
      await _syncService.pushCategory(_activeUid, row);
    }
  }

  Future<void> _syncGamification(UserProgressData progress, DailyRecord? dailyRecord) async {
    if (_syncService == null || _activeUid == CloudSyncService.guestUid) return;
    await _syncService.pushUserProgress(_activeUid, progress);
    if (dailyRecord != null) {
      await _syncService.pushDailyRecord(_activeUid, dailyRecord);
    }
  }
}
