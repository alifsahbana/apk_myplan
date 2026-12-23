import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../core/motion_system.dart';
import '../providers/task_provider.dart';
import '../providers/language_provider.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/category_dialog.dart';
import '../widgets/task_completion_experience.dart';
import '../widgets/user_avatar_widget.dart';

/// Screen 1: Beranda / Home ("Hari Ini")
/// 
/// Mengimplementasikan Blue Gradient Blur + Glassmorphism sesuai DESIGN.md dan ui_1_referensi
class HomeScreen extends StatefulWidget {
  final VoidCallback onAddTask;
  final Function(TaskModel) onTaskTapped;

  const HomeScreen({
    super.key,
    required this.onAddTask,
    required this.onTaskTapped,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isCompletedExpanded = true;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final langProv = context.watch<LanguageProvider>();
    final lang = langProv.currentLocale;
    final taskProv = context.watch<TaskProvider>();
    final user = taskProv.currentUser;
    final allToday = taskProv.todayTasks;
    final overdueTasks = taskProv.filteredOverdueTasks;
    final todayPendingTasks = taskProv.filteredTodayPendingTasks;
    final upcomingTasks = taskProv.filteredUpcomingTasks;
    final completedTasks = taskProv.filteredCompletedTasks;

    // Perhitungan target 70% (PRD FR-17)
    final totalCount = allToday.length;
    final doneTodayCount = allToday.where((t) => t.isCompleted).length;
    final percent = totalCount > 0 ? (doneTodayCount / totalCount) : 0.0;
    final percentInt = (percent * 100).toInt();
    final minRequired = (totalCount * 0.70).ceil();
    final remainingForStreak = (minRequired - doneTodayCount).clamp(0, totalCount);

    final now = DateTime.now();
    String dateFormatted;
    try {
      dateFormatted = DateFormat('EEEE, d MMM', langProv.currentLocale).format(now);
    } catch (_) {
      try {
        dateFormatted = DateFormat('EEEE, d MMM').format(now);
      } catch (_) {
        dateFormatted = '${now.day}/${now.month}/${now.year}';
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // ─── Ambient Blue Blur Glow (DESIGN.md) ───
          Positioned(
            top: -60,
            left: -40,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.gradientStart.withValues(alpha: 0.5),
                    AppColors.gradientMiddle.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 20,
            right: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.brandCyan.withValues(alpha: 0.35),
                    AppColors.gradientEnd.withValues(alpha: 0.1),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ─── Main Content ───
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 112),
              children: [
                // Top App Bar (Mobile-First Compact & Non-Overflowing)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.brandBlue.withValues(alpha: 0.22),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.asset(
                                'assets/images/app_icon.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Transform.translate(
                              offset: const Offset(0, 3.5),
                              child: Image.asset(
                                'assets/images/wordmark_myplan.png',
                                height: 26,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Drafts quick access pill (muncul jika ada draft tersimpan)
                        if (taskProv.drafts.isNotEmpty) ...[
                          GestureDetector(
                            onTap: () => _showDraftsSheet(context, lang),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceBlueTint,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.drafts_outlined, size: 13, color: AppColors.secondaryDarkBlue),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${taskProv.drafts.length}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.secondaryDarkBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        // Language toggle
                        GestureDetector(
                          onTap: () => langProv.toggleLanguage(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              langProv.isIndonesian ? 'ID' : 'EN',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.secondaryDarkBlue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        UserAvatarWidget(
                          user: user,
                          size: 32,
                          borderColor: AppColors.border,
                          borderWidth: 1.2,
                          fallbackBgColor: AppColors.surfaceSoft,
                          fallbackIconColor: AppColors.secondaryDarkBlue,
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Greeting & Date
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.wb_sunny_rounded, size: 14, color: AppColors.secondaryDarkBlue),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        dateFormatted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w400),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceBlueTint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppColors.brandBlue,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppLocalizations.tr('productiveDay', lang),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.secondaryDarkBlue),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${AppLocalizations.greeting(lang)}, ${user.name} ✨',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  AppLocalizations.tr('subtitlePrompt', lang),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),

                const SizedBox(height: 18),

                // ─── Minimalist Gamification & Streak Panel ───
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border, width: 0.9),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.secondaryDarkBlue.withValues(alpha: 0.05),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Row: Streak + XP Badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.streak.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.local_fire_department, color: AppColors.streak, size: 24),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 2,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'Streak ${user.streakCount} hari',
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w500,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppColors.streak.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: const Text(
                                              'On Fire!',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.streak,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Level ${user.currentLevel} • ${user.totalXp} XP',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.bolt, color: AppColors.xp, size: 14),
                                const SizedBox(width: 2),
                                Text(
                                  '+10 XP',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.secondaryDarkBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Progress Bar Header
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.verified, size: 15, color: AppColors.brandBlue),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '$doneTodayCount dari $totalCount tugas harian',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$percentInt% selesai',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondaryDarkBlue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Animated Gradient Progress Track
                      Container(
                        height: 8,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceBlueTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: percent.clamp(0.0, 1.0)),
                          duration: AppMotion.effectiveDuration(context, AppMotion.detail),
                          curve: AppMotion.enter,
                          builder: (context, animValue, child) {
                            return FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: animValue,
                              child: child,
                            );
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppColors.brandBlue, AppColors.brandCyan],
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Streak Threshold note (FR-17)
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Target harian (70%)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              remainingForStreak > 0
                                  ? 'Tinggal $remainingForStreak tugas lagi 🚀'
                                  : 'Target tercapai! 🎉',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: remainingForStreak > 0 ? AppColors.secondaryDarkBlue : AppColors.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // ─── Search Bar (Minimalist) ───
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => taskProv.setSearchQuery(val),
                    style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: lang == 'en'
                          ? 'Search tasks, notes, or categories...'
                          : 'Cari tugas, catatan, atau kategori...',
                      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 19, color: AppColors.textMuted),
                      suffixIcon: taskProv.searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
                              onPressed: () {
                                _searchController.clear();
                                taskProv.setSearchQuery('');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // ─── Filter Baris 1: Kategori (Dinamis dari Database) ───
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _categoryFilterChip(
                        label: AppLocalizations.tr('allCategories', lang),
                        isSelected: taskProv.selectedCategoryFilter == 'all',
                        onTap: () => taskProv.setCategoryFilter('all'),
                      ),
                      for (final cat in taskProv.categories) ...[
                        const SizedBox(width: 8),
                        _categoryFilterChip(
                          label: cat.name,
                          dotColor: cat.colorValue,
                          isSelected: taskProv.selectedCategoryFilter == cat.id,
                          count: taskProv.tasks.where((t) => t.listId == cat.id).length,
                          onTap: () => taskProv.setCategoryFilter(cat.id),
                        ),
                      ],
                      const SizedBox(width: 8),
                      _addCategoryChip(
                        label: lang == 'en' ? 'Category' : 'Kategori',
                        onTap: () => showAddCategoryDialog(
                          context,
                          onCreated: (newCat) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  lang == 'en'
                                      ? 'Category "${newCat.name}" added'
                                      : 'Kategori "${newCat.name}" ditambahkan',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // ─── Filter Baris 2: Tingkat Energi (Semua, Fokus Tinggi, Sedang, Santai) ───
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _energyFilterChip(
                        label: AppLocalizations.tr('allFilter', lang),
                        isSelected: taskProv.selectedEnergyFilter == 'all',
                        onTap: () => taskProv.setEnergyFilter('all'),
                      ),
                      const SizedBox(width: 8),
                      _energyFilterChip(
                        label: AppLocalizations.tr('highFocus', lang),
                        isSelected: taskProv.selectedEnergyFilter == 'high',
                        count: taskProv.highFocusTasksCount,
                        onTap: () => taskProv.setEnergyFilter('high'),
                      ),
                      const SizedBox(width: 8),
                      _energyFilterChip(
                        label: AppLocalizations.tr('medium', lang),
                        isSelected: taskProv.selectedEnergyFilter == 'medium',
                        count: taskProv.mediumFocusTasksCount,
                        onTap: () => taskProv.setEnergyFilter('medium'),
                      ),
                      const SizedBox(width: 8),
                      _energyFilterChip(
                        label: AppLocalizations.tr('chill', lang),
                        isSelected: taskProv.selectedEnergyFilter == 'chill',
                        count: taskProv.chillTasksCount,
                        onTap: () => taskProv.setEnergyFilter('chill'),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // ─── KELOMPOK 1: TERLAMBAT ───
                if (overdueTasks.isNotEmpty) ...[
                  Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 20, color: Color(0xFFC53D4B)),
                      const SizedBox(width: 6),
                      Text(
                        AppLocalizations.tr('overdueSection', lang),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFC53D4B),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFE3E3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFA5252), width: 0.5),
                        ),
                        child: Text(
                          '${overdueTasks.length} terlambat',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFFC53D4B),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...overdueTasks.map((task) => _buildTaskRow(task, taskProv, lang: lang)),
                  const SizedBox(height: 22),
                ],

                // ─── KELOMPOK 2: HARI INI ───
                Row(
                  children: [
                    const Icon(Icons.today, size: 19, color: AppColors.secondaryDarkBlue),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.tr('todaySection', lang),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceBlueTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${todayPendingTasks.length} fokus',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondaryDarkBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (todayPendingTasks.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.check_circle_outline, size: 36, color: AppColors.success),
                        const SizedBox(height: 8),
                        Text(
                          AppLocalizations.tr('noTasksToday', lang),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Semua tugas hari ini telah diselesaikan atau dijadwalkan.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  )
                else
                  ...todayPendingTasks.map((task) => _buildTaskRow(task, taskProv, lang: lang)),

                const SizedBox(height: 22),

                // ─── KELOMPOK 3: AKAN DATANG ───
                Row(
                  children: [
                    const Icon(Icons.upcoming_outlined, size: 19, color: AppColors.secondaryDarkBlue),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        AppLocalizations.tr('upcomingSection', lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${upcomingTasks.length} tugas',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (upcomingTasks.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Text(
                      lang == 'en' ? 'No upcoming tasks scheduled.' : 'Belum ada tugas terjadwal mendatang.',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  )
                else
                  ...upcomingTasks.map((task) => _buildTaskRow(task, taskProv, lang: lang)),

                const SizedBox(height: 22),

                // ─── Collapsible Selesai Section ───
                if (completedTasks.isNotEmpty) ...[
                  GestureDetector(
                    onTap: () => setState(() => _isCompletedExpanded = !_isCompletedExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Text(
                            '${AppLocalizations.tr('completedSection', lang)} (${completedTasks.length})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            _isCompletedExpanded ? Icons.expand_more : Icons.chevron_right,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // ─── Collapsible Selesai Section (Smooth AnimatedSize) ───
                  AnimatedSize(
                    duration: AppMotion.effectiveDuration(context, AppMotion.dialog),
                    curve: AppMotion.material,
                    child: _isCompletedExpanded
                        ? Column(
                            children: completedTasks
                                .map((task) => _buildTaskRow(task, taskProv, isDone: true, lang: lang))
                                .toList(),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),

          // ─── Floating Action Button (+) with PressScaleTap ───
          Positioned(
            right: 20,
            bottom: 20,
            child: PressScaleTap(
              onTap: widget.onAddTask,
              pressedScale: 0.93,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.brandBlue, AppColors.secondaryDarkBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.secondaryDarkBlue.withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addCategoryChip({
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.surfaceBlueTint.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppColors.brandBlue.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_rounded, size: 15, color: AppColors.secondaryDarkBlue),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.secondaryDarkBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryFilterChip({
    required String label,
    Color? dotColor,
    required bool isSelected,
    int? count,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.secondaryDarkBlue : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.secondaryDarkBlue : AppColors.border,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.secondaryDarkBlue.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? Colors.white : dotColor,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w500,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white.withValues(alpha: 0.25) : AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.secondaryDarkBlue,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _energyFilterChip({
    required String label,
    required bool isSelected,
    int? count,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.secondaryDarkBlue : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.secondaryDarkBlue : AppColors.border,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.secondaryDarkBlue.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w500,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: isSelected ? Colors.white.withValues(alpha: 0.25) : AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: isSelected ? Colors.white : AppColors.secondaryDarkBlue,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTaskRow(TaskModel task, TaskProvider taskProv, {bool isDone = false, required String lang}) {
    final now = DateTime.now();
    final isToday = task.date.year == now.year &&
        task.date.month == now.month &&
        task.date.day == now.day;
    final datePrefix = !isToday ? '${task.date.day}/${task.date.month} • ' : '';
    final timeStr = task.startTime != null
        ? '$datePrefix${task.startTime!.hour.toString().padLeft(2, '0')}.${task.startTime!.minute.toString().padLeft(2, '0')}'
        : (!isToday ? '${task.date.day}/${task.date.month} • 23.59' : null);

    final subDone = task.subtasks.where((s) => s.isCompleted).length;
    final subTotal = task.subtasks.length;

    return PressScaleTap(
      pressedScale: 0.985,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: isDone ? Colors.white.withValues(alpha: 0.85) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone ? AppColors.borderLight : AppColors.border,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDone ? 0.01 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => widget.onTaskTapped(task),
        borderRadius: BorderRadius.circular(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Checkbox Circle (Proporsional 24x24)
            GestureDetector(
              onTap: () => TaskCompletionExperience.startFlow(context, task),
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone ? AppColors.brandBlue : AppColors.surfaceSoft,
                    border: Border.all(
                      color: isDone ? AppColors.brandBlue : AppColors.border,
                      width: 1.5,
                    ),
                  ),
                  child: isDone
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Baris 1: Judul Tugas (Expanded) & Waktu/Tanggal (Kanan Atas)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          task.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isDone ? AppColors.textMuted : AppColors.textPrimary,
                            decoration: isDone ? TextDecoration.lineThrough : null,
                            height: 1.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (timeStr != null) ...[
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.schedule, size: 12, color: AppColors.textMuted),
                              const SizedBox(width: 3),
                              Text(
                                timeStr,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Baris 2: Metadata Badges (Status, Kategori, Prioritas, Subtugas) & Tag XP
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // 1. Badge Status Khusus (Terlambat / Mendekati Deadline)
                            if (isDone && task.isCompletedLate)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF3DC),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFE59900), width: 0.5),
                                ),
                                child: Text(
                                  AppLocalizations.tr('completedLateTag', lang),
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFB96B12)),
                                ),
                              )
                            else if (!isDone && task.isApproachingDeadline)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFF3DC),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFE59900), width: 0.5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.access_time_rounded, size: 11, color: Color(0xFFB96B12)),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${AppLocalizations.tr('deadlineApproach', lang)} ${task.minutesUntilDeadline}m ${AppLocalizations.tr('doNow', lang)}',
                                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Color(0xFFB96B12)),
                                    ),
                                  ],
                                ),
                              )
                            else if (!isDone && task.isLate)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE3E3),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFFA5252), width: 0.5),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.warning_amber_rounded, size: 11, color: Color(0xFFC53D4B)),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${AppLocalizations.tr('lateMinutes', lang)} ${task.formattedLateDuration(lang)}',
                                      style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Color(0xFFC53D4B)),
                                    ),
                                  ],
                                ),
                              ),

                            // 2. Category badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: task.categoryColorValue,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    task.categoryName,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // 3. Priority badge
                            if (task.energyLevel == EnergyLevel.high)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceBlueTint,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.priority_high, size: 12, color: AppColors.secondaryDarkBlue),
                                    const SizedBox(width: 2),
                                    Text(
                                      AppLocalizations.tr('highFocusShort', lang),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.secondaryDarkBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (task.recurrenceRule == 'daily' || task.recurrenceRule == 'weekly')
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.repeat_rounded, size: 11, color: AppColors.brandBlue),
                                    const SizedBox(width: 3),
                                    Text(
                                      task.recurrenceRule == 'daily'
                                          ? (lang == 'en' ? 'Daily' : 'Harian')
                                          : (lang == 'en' ? 'Weekly' : 'Mingguan'),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.secondaryDarkBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (task.energyLevel == EnergyLevel.medium)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F5E9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  AppLocalizations.tr('mediumShort', lang),
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFF2E7D32)),
                                ),
                              )
                            else if (task.energyLevel == EnergyLevel.chill)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  AppLocalizations.tr('chillShort', lang),
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                                ),
                              ),

                            // 4. Subtasks badge
                            if (subTotal > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.checklist, size: 12, color: AppColors.textSecondary),
                                    const SizedBox(width: 3),
                                    Text(
                                      '${lang == 'en' ? 'Subtasks' : 'Subtugas'} $subDone/$subTotal',
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // 5. XP Tag (Kanan Bawah)
                      Text(
                        isDone ? '+10 XP Didapat' : '+10 XP',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDone ? AppColors.brandBlue : AppColors.brandSky,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  /// Bottom sheet untuk melihat, mempublikasikan, atau menghapus Draft Tugas
  void _showDraftsSheet(BuildContext context, String lang) {
    final isEn = lang == 'en';
    AppMotion.showAppBottomSheet(
      context: context,
      builder: (ctx) {
        return Consumer<TaskProvider>(
          builder: (context, taskProv, _) {
            final drafts = taskProv.drafts;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.72,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Icon(Icons.drafts_outlined, color: AppColors.secondaryDarkBlue, size: 22),
                      const SizedBox(width: 8),
                      Text(
                        isEn ? 'Saved Drafts (${drafts.length})' : 'Draft Tugas (${drafts.length})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (drafts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          isEn ? 'No saved drafts yet.' : 'Belum ada draft tersimpan.',
                          style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: drafts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final draft = drafts[index];
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceBlueTint.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        draft.title,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: draft.categoryColorValue.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        draft.categoryName,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: draft.categoryColorValue,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (draft.notes.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    draft.notes,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () {
                                          taskProv.publishDraft(draft.taskId);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                isEn
                                                    ? 'Draft moved to active tasks.'
                                                    : 'Draft dipindahkan ke daftar tugas aktif.',
                                              ),
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.publish_rounded, size: 15),
                                        label: Text(
                                          isEn ? 'Publish' : 'Jadikan Tugas',
                                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.secondaryDarkBlue,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      onPressed: () => taskProv.deleteDraft(draft.taskId),
                                      icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFD93025), size: 20),
                                      tooltip: isEn ? 'Delete draft' : 'Hapus draft',
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}