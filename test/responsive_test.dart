import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:apk_myplant/core/app_router.dart';
import 'package:apk_myplant/database/app_database.dart';
import 'package:apk_myplant/features/auth/data/auth_service.dart';
import 'package:apk_myplant/features/auth/providers/auth_provider.dart';
import 'package:apk_myplant/features/gamification/domain/gamification_service.dart';
import 'package:apk_myplant/features/sync/data/cloud_sync_service.dart';
import 'package:apk_myplant/features/tasks/data/task_list_repository.dart';
import 'package:apk_myplant/features/tasks/data/task_repository.dart';
import 'package:apk_myplant/features/tasks/providers/tasks_provider.dart';
import 'package:apk_myplant/providers/language_provider.dart';
import 'package:apk_myplant/providers/task_provider.dart';
import 'package:apk_myplant/screens/add_task_modal.dart';
import 'package:apk_myplant/screens/calendar_screen.dart';
import 'package:apk_myplant/screens/home_screen.dart';
import 'package:apk_myplant/screens/profile_screen.dart';
import 'package:apk_myplant/screens/splash_screen.dart';
import 'package:apk_myplant/theme/app_theme.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
  });

  const widths = <double>[320, 360, 375, 390, 414];

  for (final width in widths) {
    testWidgets('No layout overflow at ${width.toInt()}dp width across screens', (tester) async {
      tester.view.physicalSize = Size(width * 2, 800 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      final taskRepo = TaskRepository(db);
      final listRepo = TaskListRepository(db);
      final gamification = GamificationService(db);
      final authService = AuthService(firebaseAvailable: false);
      final syncService = CloudSyncService(db, firebaseAvailable: false);
      final taskProvider = TaskProvider(
        database: db,
        gamificationService: gamification,
        syncService: syncService,
      );
      final authProvider = AuthProvider(
        authService: authService,
        syncService: syncService,
      );

      Widget wrap(Widget child) {
        return MultiProvider(
          providers: [
            Provider<AppDatabase>.value(value: db),
            Provider<TaskRepository>.value(value: taskRepo),
            Provider<TaskListRepository>.value(value: listRepo),
            Provider<GamificationService>.value(value: gamification),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider(
              create: (_) => TasksProvider(
                taskRepository: taskRepo,
                listRepository: listRepo,
                gamificationService: gamification,
              ),
            ),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: child,
          ),
        );
      }

      // 0. SplashScreen
      await tester.pumpWidget(wrap(const SplashScreen()));
      await tester.pump(const Duration(milliseconds: 250));

      // 1. HomeScreen
      await tester.pumpWidget(wrap(HomeScreen(onAddTask: () {}, onTaskTapped: (_) {})));
      await tester.pumpAndSettle();

      // 2. CalendarScreen (strip + full month view)
      await tester.pumpWidget(wrap(const CalendarScreen()));
      await tester.pumpAndSettle();

      // 3. ProfileScreen
      await tester.pumpWidget(wrap(const ProfileScreen()));
      await tester.pumpAndSettle();

      // 4. AddTaskModal
      await tester.pumpWidget(wrap(const Scaffold(body: AddTaskModal(initialUserId: 'guest'))));
      await tester.pumpAndSettle();

      // 5. MainShell Bottom Navigation check
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AppDatabase>.value(value: db),
            Provider<TaskRepository>.value(value: taskRepo),
            Provider<TaskListRepository>.value(value: listRepo),
            Provider<GamificationService>.value(value: gamification),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider<TaskProvider>.value(value: taskProvider),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: AppRouter.router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await db.close();
    });
  }
}
