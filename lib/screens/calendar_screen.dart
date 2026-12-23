import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../core/motion_system.dart';
import '../providers/task_provider.dart';
import '../providers/language_provider.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/task_completion_experience.dart';
import 'task_detail_screen.dart';

/// Screen 2: Kalender & Timeline
/// 
/// Sesuai PRD FR-05 dan DESIGN.md Section 6.2:
/// - Melihat agenda per tanggal
/// - Navigasi tanggal yang responsif
/// - Timeline tugas terjadwal
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _selectedDate;
  late DateTime _focusedMonth;
  bool _isMonthView = false;
  final ScrollController _stripScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _focusedMonth = DateTime(now.year, now.month, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollStripToSelected());
  }

  @override
  void dispose() {
    _stripScrollController.dispose();
    super.dispose();
  }

  List<DateTime> get _daysInFocusedMonth {
    final daysCount = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    return List.generate(
      daysCount,
      (i) => DateTime(_focusedMonth.year, _focusedMonth.month, i + 1),
    );
  }

  void _selectDate(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    setState(() {
      _selectedDate = normalized;
      _focusedMonth = DateTime(normalized.year, normalized.month, 1);
    });
    if (!_isMonthView) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollStripToSelected());
    }
  }

  void _changeMonth(int delta) {
    final targetMonth = DateTime(_focusedMonth.year, _focusedMonth.month + delta, 1);
    final maxDay = DateUtils.getDaysInMonth(targetMonth.year, targetMonth.month);
    final clampedDay = _selectedDate.day.clamp(1, maxDay);
    _selectDate(DateTime(targetMonth.year, targetMonth.month, clampedDay));
  }

  void _scrollStripToSelected() {
    if (!_stripScrollController.hasClients) return;
    if (_selectedDate.year != _focusedMonth.year || _selectedDate.month != _focusedMonth.month) {
      return;
    }
    const itemWidth = 72.0; // 64 width + 8 margin
    final targetOffset = ((_selectedDate.day - 1) * itemWidth) -
        (MediaQuery.of(context).size.width / 2) +
        (itemWidth / 2);
    final maxExtent = _stripScrollController.position.maxScrollExtent;
    _stripScrollController.animateTo(
      targetOffset.clamp(0.0, maxExtent),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openDatePicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.secondaryDarkBlue,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppColors.textPrimary,
            ),
            dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      _selectDate(picked);
    }
  }

  String _formatMonth(DateTime dt, String locale) {
    try {
      return DateFormat('MMMM yyyy', locale).format(dt);
    } catch (_) {
      try {
        return DateFormat('MMMM yyyy').format(dt);
      } catch (_) {
        return '${dt.month}/${dt.year}';
      }
    }
  }

  String _formatDayName(DateTime dt, String locale) {
    try {
      return DateFormat('E', locale).format(dt);
    } catch (_) {
      try {
        return DateFormat('E').format(dt);
      } catch (_) {
        const days = ['MIN', 'SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB'];
        return days[dt.weekday % 7];
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final langProv = context.watch<LanguageProvider>();
    final taskProv = context.watch<TaskProvider>();
    final locale = langProv.currentLocale;

    final selectedDate = _selectedDate;
    final isTodaySelected = selectedDate.year == DateTime.now().year &&
        selectedDate.month == DateTime.now().month &&
        selectedDate.day == DateTime.now().day;

    // Filter tugas berdasarkan tanggal yang dipilih
    final tasksForSelectedDate = taskProv.tasks.where((t) {
      return t.date.year == selectedDate.year &&
          t.date.month == selectedDate.month &&
          t.date.day == selectedDate.day;
    }).toList();

    final scheduledTasks = tasksForSelectedDate.where((t) => t.startTime != null).toList()
      ..sort((a, b) {
        final aMinutes = a.startTime!.hour * 60 + a.startTime!.minute;
        final bMinutes = b.startTime!.hour * 60 + b.startTime!.minute;
        return aMinutes.compareTo(bMinutes);
      });

    final unscheduledTasks = tasksForSelectedDate.where((t) => t.startTime == null).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ─── Header ───
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Image.asset(
                            'assets/images/wordmark_myplan.png',
                            height: 15,
                            fit: BoxFit.contain,
                          ),
                        ),
                        Text(
                          AppLocalizations.tr('calendarTitle', locale),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceBlueTint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      locale == 'en' ? '${tasksForSelectedDate.length} tasks' : '${tasksForSelectedDate.length} tugas',
                      style: const TextStyle(
                        color: AppColors.secondaryDarkBlue,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ─── Month & Navigation Bar ───
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Flexible(
                    child: GestureDetector(
                      onTap: _openDatePicker,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.calendar_month_rounded, size: 15, color: AppColors.secondaryDarkBlue),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _formatMonth(_focusedMonth, locale),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: AppColors.secondaryDarkBlue),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  _monthNavIconButton(
                    icon: Icons.chevron_left_rounded,
                    onTap: () => _changeMonth(-1),
                  ),
                  const SizedBox(width: 4),
                  _monthNavIconButton(
                    icon: Icons.chevron_right_rounded,
                    onTap: () => _changeMonth(1),
                  ),
                  const Spacer(),
                  if (!isTodaySelected)
                    GestureDetector(
                      onTap: () => _selectDate(DateTime.now()),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          AppLocalizations.tr('today', locale),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondaryDarkBlue,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      setState(() => _isMonthView = !_isMonthView);
                      if (!_isMonthView) {
                        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollStripToSelected());
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: _isMonthView ? AppColors.secondaryDarkBlue : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isMonthView ? AppColors.secondaryDarkBlue : AppColors.borderLight,
                        ),
                      ),
                      child: Icon(
                        _isMonthView ? Icons.view_week_outlined : Icons.calendar_view_month_rounded,
                        size: 18,
                        color: _isMonthView ? Colors.white : AppColors.secondaryDarkBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // ─── Date Picker Strip OR Full Month Grid ───
            if (_isMonthView)
              _buildFullMonthCalendar(taskProv, locale)
            else
              SizedBox(
                height: 96,
                child: ListView.builder(
                  controller: _stripScrollController,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _daysInFocusedMonth.length,
                  itemBuilder: (context, index) {
                    final day = _daysInFocusedMonth[index];
                    final isSelected = day.year == selectedDate.year &&
                        day.month == selectedDate.month &&
                        day.day == selectedDate.day;
                    final now = DateTime.now();
                    final isToday = day.year == now.year &&
                        day.month == now.month &&
                        day.day == now.day;

                    final hasTasks = taskProv.tasks.any((t) =>
                        t.date.year == day.year &&
                        t.date.month == day.month &&
                        t.date.day == day.day);

                    return GestureDetector(
                      onTap: () => _selectDate(day),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 64,
                        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.secondaryDarkBlue
                              : isToday
                                  ? AppColors.surfaceBlueTint
                                  : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.secondaryDarkBlue
                                : isToday
                                    ? AppColors.brandBlue
                                    : AppColors.borderLight,
                            width: isToday || isSelected ? 1.5 : 0.8,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.secondaryDarkBlue.withValues(alpha: 0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _formatDayName(day, locale).toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w500,
                                color: isSelected ? Colors.white.withValues(alpha: 0.8) : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${day.day}',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w500,
                                color: isSelected ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (hasTasks)
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: isSelected ? AppColors.brandCyan : AppColors.brandBlue,
                                  shape: BoxShape.circle,
                                ),
                              )
                            else
                              const SizedBox(height: 5),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

            const SizedBox(height: 12),

            // ─── Timeline / Agenda Body ───
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  // Date Header
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          DateFormat('EEEE, d MMMM yyyy', locale).format(selectedDate),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (tasksForSelectedDate.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 24),
                      padding: const EdgeInsets.all(32),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.event_available, color: AppColors.brandBlue, size: 32),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            AppLocalizations.tr('noActivities', locale),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppLocalizations.tr('noAgendaYet', locale),
                            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    // Scheduled tasks timeline
                    if (scheduledTasks.isNotEmpty) ...[
                      Text(
                        AppLocalizations.tr('onSchedule', locale),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.0,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...scheduledTasks.map((t) => _timelineItem(t, taskProv, locale: locale)),
                      const SizedBox(height: 14),
                    ],

                    // Unscheduled tasks
                    if (unscheduledTasks.isNotEmpty) ...[
                      Text(
                        AppLocalizations.tr('allDayLabel', locale),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.0,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...unscheduledTasks.map((t) => _timelineItem(t, taskProv, locale: locale)),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timelineItem(TaskModel task, TaskProvider taskProv, {required String locale}) {
    final timeStr = task.startTime != null
        ? '${task.startTime!.hour.toString().padLeft(2, '0')}:${task.startTime!.minute.toString().padLeft(2, '0')}'
        : AppLocalizations.tr('allDay', locale);

    final isDone = task.isCompleted;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDone ? AppColors.borderLight : AppColors.border,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              AppMotion.sharedDetailRoute(TaskDetailScreen(task: task)),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => TaskCompletionExperience.startFlow(context, task),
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
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              task.title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: isDone ? AppColors.textMuted : AppColors.textPrimary,
                                decoration: isDone ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          if (isDone && task.isCompletedLate) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3DC),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFE59900), width: 0.5),
                              ),
                              child: Text(
                                AppLocalizations.tr('completedLateTag', locale),
                                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFB96B12)),
                              ),
                            ),
                          ] else if (!isDone && task.isApproachingDeadline) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                    '${AppLocalizations.tr('deadlineApproach', locale)} ${task.minutesUntilDeadline}m ${AppLocalizations.tr('doNow', locale)}',
                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Color(0xFFB96B12)),
                                  ),
                                ],
                              ),
                            ),
                          ] else if (!isDone && task.isLate) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                                    '${AppLocalizations.tr('lateMinutes', locale)} ${task.formattedLateDuration(locale)}',
                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Color(0xFFC53D4B)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.schedule, size: 12, color: AppColors.textMuted),
                              const SizedBox(width: 4),
                              Text(
                                timeStr,
                                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                            ],
                          ),
                          // Category chip
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: task.categoryColorValue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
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
                          if (task.energyLevel == EnergyLevel.high)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceBlueTint,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppLocalizations.tr('highFocusShort', locale),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.secondaryDarkBlue,
                                ),
                              ),
                            )
                          else if (task.energyLevel == EnergyLevel.medium)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppLocalizations.tr('mediumShort', locale),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF2E7D32),
                                ),
                              ),
                            )
                          else if (task.energyLevel == EnergyLevel.chill)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceSoft,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                AppLocalizations.tr('chillShort', locale),
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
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
      ),
    );
  }

  Widget _monthNavIconButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Icon(icon, size: 18, color: AppColors.secondaryDarkBlue),
      ),
    );
  }

  Widget _buildFullMonthCalendar(TaskProvider taskProv, String locale) {
    final daysInMonth = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekdayOffset = _focusedMonth.weekday - 1; // Senin = 0 .. Minggu = 6
    final totalCells = firstWeekdayOffset + daysInMonth;
    final now = DateTime.now();

    final weekdayLabels = locale == 'en'
        ? const ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN']
        : const ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'MIN'];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: weekdayLabels
                .map(
                  (label) => Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 1.05,
            ),
            itemCount: totalCells,
            itemBuilder: (_, index) {
              if (index < firstWeekdayOffset) {
                return const SizedBox.shrink();
              }
              final dayNum = index - firstWeekdayOffset + 1;
              final day = DateTime(_focusedMonth.year, _focusedMonth.month, dayNum);
              final isSelected = day.year == _selectedDate.year &&
                  day.month == _selectedDate.month &&
                  day.day == _selectedDate.day;
              final isToday = day.year == now.year &&
                  day.month == now.month &&
                  day.day == now.day;

              final hasTasks = taskProv.tasks.any((t) =>
                  t.date.year == day.year &&
                  t.date.month == day.month &&
                  t.date.day == day.day);

              return GestureDetector(
                onTap: () => _selectDate(day),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.secondaryDarkBlue
                        : isToday
                            ? AppColors.surfaceBlueTint
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: isToday && !isSelected
                        ? Border.all(color: AppColors.brandBlue, width: 1.2)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNum',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected || isToday ? FontWeight.w500 : FontWeight.w500,
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        width: 4.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasTasks
                              ? (isSelected ? AppColors.brandCyan : AppColors.brandBlue)
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
