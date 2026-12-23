import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'database/app_database.dart';
import 'features/auth/data/auth_service.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/sync/data/cloud_sync_service.dart';
import 'features/tasks/data/task_repository.dart';
import 'features/tasks/data/task_list_repository.dart';
import 'features/tasks/providers/tasks_provider.dart';
import 'features/gamification/domain/gamification_service.dart';
import 'providers/language_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'providers/task_provider.dart';
import 'core/app_router.dart';
import 'core/services/notification_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  await initializeDateFormatting('en_US', null);
  await NotificationService.instance.initialize();

  // Initialize Firebase (Web memakai FirebaseOptions resmi, Android memakai google-services.json)
  bool firebaseAvailable = false;
  try {
    if (kIsWeb) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyB2fDDOvqiUSz8vyH9wbG8TtPqi01o6ZrQ',
          appId: '1:899698863765:web:854a4a325626313dd0759c',
          messagingSenderId: '899698863765',
          projectId: 'myplan-c8787',
          authDomain: 'myplan-c8787.firebaseapp.com',
          storageBucket: 'myplan-c8787.firebasestorage.app',
          measurementId: 'G-3514C2DYHZ',
        ),
      );
    } else {
      await Firebase.initializeApp();
    }
    firebaseAvailable = true;
  } catch (e) {
    debugPrint('Firebase initialization skipped (Guest mode): $e');
  }

  // Initialize database
  final database = AppDatabase();

  // Initialize repositories & services
  final taskRepo = TaskRepository(database);
  final listRepo = TaskListRepository(database);
  final gamificationService = GamificationService(database);
  final authService = AuthService(firebaseAvailable: firebaseAvailable);
  final syncService = CloudSyncService(database, firebaseAvailable: firebaseAvailable);

  final taskProvider = TaskProvider(
    database: database,
    gamificationService: gamificationService,
    syncService: syncService,
  );

  final authProvider = AuthProvider(
    authService: authService,
    syncService: syncService,
    onUserSessionChanged: ({
      required String uid,
      required String displayName,
      String? email,
      String? photoUrl,
      required bool isGuest,
    }) async {
      await taskProvider.setActiveUserSession(
        uid: uid,
        displayName: displayName,
        email: email,
        photoUrl: photoUrl,
        isGuest: isGuest,
      );
    },
  );

  // Pulihkan sesi autentikasi secara asinkron tanpa menghambat tampilan awal (Guest-First)
  authProvider.initializeSession();

  runApp(MyPlanApp(
    database: database,
    taskRepository: taskRepo,
    listRepository: listRepo,
    gamificationService: gamificationService,
    authProvider: authProvider,
    taskProvider: taskProvider,
  ));
}

class MyPlanApp extends StatelessWidget {
  final AppDatabase database;
  final TaskRepository taskRepository;
  final TaskListRepository listRepository;
  final GamificationService gamificationService;
  final AuthProvider authProvider;
  final TaskProvider taskProvider;

  const MyPlanApp({
    super.key,
    required this.database,
    required this.taskRepository,
    required this.listRepository,
    required this.gamificationService,
    required this.authProvider,
    required this.taskProvider,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Database provider
        Provider<AppDatabase>.value(value: database),

        // Repository & service providers
        Provider<TaskRepository>.value(value: taskRepository),
        Provider<TaskListRepository>.value(value: listRepository),
        Provider<GamificationService>.value(value: gamificationService),

        // State providers
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider(
          create: (_) => TasksProvider(
            taskRepository: taskRepository,
            listRepository: listRepository,
            gamificationService: gamificationService,
          ),
        ),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
      ],
      child: Consumer<LanguageProvider>(
        builder: (context, langProv, _) {
          return MaterialApp.router(
            title: 'MyPlan',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            routerConfig: AppRouter.router,
            locale: Locale(langProv.currentLocale),
          );
        },
      ),
    );
  }
}
