import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:apk_myplant/main.dart';
import 'package:apk_myplant/database/app_database.dart';
import 'package:apk_myplant/features/auth/data/auth_service.dart';
import 'package:apk_myplant/features/auth/providers/auth_provider.dart';
import 'package:apk_myplant/features/sync/data/cloud_sync_service.dart';
import 'package:apk_myplant/features/tasks/data/task_repository.dart';
import 'package:apk_myplant/features/tasks/data/task_list_repository.dart';
import 'package:apk_myplant/features/gamification/domain/gamification_service.dart';
import 'package:apk_myplant/providers/task_provider.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('MyPlan smoke test', (WidgetTester tester) async {
    // Initialize in-memory test database, repositories, and services
    final database = AppDatabase(NativeDatabase.memory());
    final taskRepo = TaskRepository(database);
    final listRepo = TaskListRepository(database);
    final gamificationService = GamificationService(database);
    final authService = AuthService(firebaseAvailable: false);
    final syncService = CloudSyncService(database, firebaseAvailable: false);
    final taskProvider = TaskProvider(
      database: database,
      gamificationService: gamificationService,
      syncService: syncService,
    );
    final authProvider = AuthProvider(
      authService: authService,
      syncService: syncService,
    );
    
    // Build our app and trigger a frame.
    await tester.pumpWidget(MyPlanApp(
      database: database,
      taskRepository: taskRepo,
      listRepository: listRepo,
      gamificationService: gamificationService,
      authProvider: authProvider,
      taskProvider: taskProvider,
    ));

    await tester.pumpAndSettle();

    // Verify that the app builds.
    expect(find.byType(MyPlanApp), findsOneWidget);

    await database.close();
  });
}
