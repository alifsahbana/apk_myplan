import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/language_provider.dart';
import '../providers/task_provider.dart';
import '../features/auth/providers/auth_provider.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';
import '../screens/splash_screen.dart';
import '../screens/home_screen.dart';
import '../screens/calendar_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/task_detail_screen.dart';
import '../screens/add_task_modal.dart';
import '../models/models.dart';
import 'motion_system.dart';

/// MyPlan App Router configuration
/// 
/// Main routes:
/// - / (home) - Beranda
/// - /calendar - Kalender
/// - /tasks - Tugas (uses home with different tab)
/// - /profile - Profil
/// - /task/:id - Task Detail
class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: '/splash',
    routes: [
      // Splash Screen (tampil sekali saat cold start, lalu Fade Through ke Beranda)
      GoRoute(
        path: '/splash',
        name: 'splash',
        pageBuilder: (context, state) => AppMotion.fadeThroughPage(
          key: state.pageKey,
          child: SplashScreen(
            onInitialize: () => context.read<AuthProvider>().initializeSession(),
          ),
        ),
      ),

      // Shell route for bottom navigation
      ShellRoute(
        builder: (context, state, child) {
          return MainShell(child: child);
        },
        routes: [
          GoRoute(
            path: '/',
            name: 'home',
            pageBuilder: (context, state) => AppMotion.fadeThroughPage(
              key: state.pageKey,
              child: HomeScreen(
                onAddTask: () => _showAddTaskModal(context),
                onTaskTapped: (task) => _navigateToTaskDetail(context, task),
              ),
            ),
          ),
          GoRoute(
            path: '/calendar',
            name: 'calendar',
            pageBuilder: (context, state) => AppMotion.fadeThroughPage(
              key: state.pageKey,
              child: const CalendarScreen(),
            ),
          ),
          GoRoute(
            path: '/profile',
            name: 'profile',
            pageBuilder: (context, state) => AppMotion.fadeThroughPage(
              key: state.pageKey,
              child: const ProfileScreen(),
            ),
          ),
        ],
      ),
      
      // Task detail route (Shared-Axis / Detail transition + reverse on back)
      GoRoute(
        path: '/task/:id',
        name: 'task-detail',
        pageBuilder: (context, state) {
          final taskId = state.pathParameters['id']!;
          return AppMotion.sharedDetailPage(
            key: state.pageKey,
            child: TaskDetailScreen(
              task: TaskModel(
                taskId: taskId,
                userId: 'user-default',
                title: 'Loading...',
                energyLevel: EnergyLevel.medium,
                date: DateTime.now(),
              ),
            ),
          );
        },
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Page not found: ${state.uri}'),
      ),
    ),
  );

  static void _showAddTaskModal(BuildContext context) {
    final activeUid = context.read<TaskProvider>().activeUid;
    AppMotion.showAppBottomSheet(
      context: context,
      builder: (context) => AddTaskModal(initialUserId: activeUid),
    );
  }

  static void _navigateToTaskDetail(BuildContext context, TaskModel task) {
    context.push('/task/${task.taskId}');
  }
}

/// Main shell with bottom navigation
class MainShell extends StatefulWidget {
  final Widget child;
  
  const MainShell({super.key, required this.child});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _getCurrentIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    switch (location) {
      case '/':
        return 0;
      case '/calendar':
        return 1;
      case '/profile':
        return 2;
      default:
        return 0;
    }
  }

  void _onTap(int index) {
    switch (index) {
      case 0:
        context.go('/');
        break;
      case 1:
        context.go('/calendar');
        break;
      case 2:
        context.go('/profile');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _getCurrentIndex(context);
    final lang = context.watch<LanguageProvider>().currentLocale;

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(
            top: BorderSide(color: AppColors.border, width: 0.8),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondaryDarkBlue.withValues(alpha: 0.05),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _navItem(0, currentIndex, Icons.today_outlined, Icons.today_rounded, AppLocalizations.tr('navToday', lang)),
                const SizedBox(width: 6),
                _navItem(1, currentIndex, Icons.calendar_month_outlined, Icons.calendar_month_rounded, AppLocalizations.tr('navCalendar', lang)),
                const SizedBox(width: 6),
                _navItem(2, currentIndex, Icons.person_outline_rounded, Icons.person_rounded, AppLocalizations.tr('navProfile', lang)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int index, int currentIndex, IconData icon, IconData activeIcon, String label) {
    final isActive = currentIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => _onTap(index),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.surfaceBlueTint
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isActive ? activeIcon : icon,
                color: isActive ? AppColors.brandBlue : AppColors.textMuted,
                size: 22,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w500 : FontWeight.w400,
                  color: isActive ? AppColors.brandBlue : AppColors.textMuted,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
