import 'dart:convert';
import 'dart:io' if (dart.library.html) 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/models.dart';
import 'web_download_stub.dart' if (dart.library.html) 'web_download_web.dart';

/// Service untuk mengekspor laporan produktivitas tugas ke format TXT
/// Mendukung Android (file lokal + Share Sheet) dan Web/PWA (browser download + Share/Copy)
class ReportExportService {
  ReportExportService._();

  static String generateFileName() {
    final timeStamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    return 'Laporan_MyPlan_$timeStamp.txt';
  }

  /// Menghasilkan string teks laporan lengkap
  static String generateReportText({
    required UserModel user,
    required List<TaskModel> tasks,
    required List<CategoryModel> categories,
  }) {
    final now = DateTime.now();
    String formattedDate;
    try {
      final dateFormat = DateFormat('EEEE, d MMMM yyyy - HH:mm', 'id_ID');
      formattedDate = '${dateFormat.format(now)} WIB';
    } catch (_) {
      final dateFormat = DateFormat('yyyy-MM-dd HH:mm');
      formattedDate = '${dateFormat.format(now)} WIB';
    }

    final totalTasks = tasks.length;
    final completedOnTime = tasks.where((t) => t.isCompletedOnTime).length;
    final completedLate = tasks.where((t) => t.isCompletedLate).length;
    final totalCompleted = tasks.where((t) => t.isCompleted).length;
    final pendingNormal = tasks
        .where((t) => !t.isCompleted && !t.isLate && !t.isApproachingDeadline)
        .length;
    final pendingApproaching = tasks.where((t) => t.isApproachingDeadline).length;
    final pendingLate = tasks.where((t) => !t.isCompleted && t.isLate).length;

    final completionRate = totalTasks > 0
        ? ((totalCompleted / totalTasks) * 100).toStringAsFixed(1)
        : '0.0';

    final buffer = StringBuffer();
    buffer.writeln('======================================================================');
    buffer.writeln('                     LAPORAN PRODUKTIVITAS MYPLAN');
    buffer.writeln('======================================================================');
    buffer.writeln('Waktu Export    : $formattedDate');
    buffer.writeln('Pengguna        : ${user.name}');
    buffer.writeln('Status Level    : Level ${user.currentLevel} (Planner Hebat)');
    buffer.writeln('Total XP        : ${user.totalXp} XP');
    buffer.writeln('Streak Berjalan : ${user.streakCount} Hari');
    buffer.writeln('Target Harian   : Memenuhi ambang batas 70%');
    buffer.writeln('');
    buffer.writeln('----------------------------------------------------------------------');
    buffer.writeln('RINGKASAN TUGAS');
    buffer.writeln('----------------------------------------------------------------------');
    buffer.writeln('Total Seluruh Tugas       : $totalTasks');
    buffer.writeln('- Selesai Tepat Waktu     : $completedOnTime tugas');
    buffer.writeln('- Selesai Terlambat       : $completedLate tugas');
    buffer.writeln('- Belum Selesai (Normal)  : $pendingNormal tugas');
    buffer.writeln('- Mendekati Deadline (<30m): $pendingApproaching tugas');
    buffer.writeln('- Terlambat (Lewat Deadline): $pendingLate tugas');
    buffer.writeln('Tingkat Penyelesaian      : $completionRate% ($totalCompleted/$totalTasks)');
    buffer.writeln('');
    buffer.writeln('----------------------------------------------------------------------');
    buffer.writeln('DAFTAR TUGAS TERPERINCI');
    buffer.writeln('----------------------------------------------------------------------');

    if (tasks.isEmpty) {
      buffer.writeln('(Belum ada tugas yang tercatat)');
    } else {
      for (int i = 0; i < tasks.length; i++) {
        final task = tasks[i];
        final num = i + 1;

        String statusTag;
        if (task.isCompleted) {
          statusTag = task.isCompletedLate ? '[SELESAI TERLAMBAT]' : '[SELESAI TEPAT WAKTU]';
        } else if (task.isLate) {
          statusTag = '[TERLAMBAT ${task.formattedLateDuration('id')}]';
        } else if (task.isApproachingDeadline) {
          statusTag = '[MENDEKATI DEADLINE: ${task.minutesUntilDeadline}m]';
        } else {
          statusTag = '[MENUNGGU]';
        }

        String energyText;
        switch (task.energyLevel) {
          case EnergyLevel.high:
            energyText = 'Fokus Tinggi';
            break;
          case EnergyLevel.medium:
            energyText = 'Sedang';
            break;
          case EnergyLevel.chill:
            energyText = 'Santai';
            break;
        }

        final dateStr = DateFormat('dd MMM yyyy').format(task.date);
        final timeStr = task.startTime != null
            ? '${task.startTime!.hour.toString().padLeft(2, '0')}:${task.startTime!.minute.toString().padLeft(2, '0')}'
            : '23:59 (Sepanjang hari)';

        buffer.writeln('$num. $statusTag ${task.title}');
        buffer.writeln('    Kategori   : ${task.categoryName} | Energi: $energyText');
        buffer.writeln('    Jadwal     : $dateStr, Pukul $timeStr');

        if (task.notes.isNotEmpty) {
          buffer.writeln('    Catatan    : ${task.notes}');
        }

        if (task.subtasks.isNotEmpty) {
          final subDone = task.subtasks.where((s) => s.isCompleted).length;
          buffer.writeln('    Sub-tugas ($subDone/${task.subtasks.length}):');
          for (final st in task.subtasks) {
            final check = st.isCompleted ? '[✓]' : '[ ]';
            buffer.writeln('      $check ${st.title}');
          }
        }
        buffer.writeln('');
      }
    }

    buffer.writeln('======================================================================');
    buffer.writeln('               Dicetak otomatis melalui MyPlan App');
    buffer.writeln('======================================================================');

    return buffer.toString();
  }

  /// Menyimpan laporan ke file .txt (Android: folder dokumen lokal; Web: trigger download browser).
  /// Mengembalikan nama/path file untuk ditampilkan di UI.
  static Future<String> exportReportFile({
    required UserModel user,
    required List<TaskModel> tasks,
    required List<CategoryModel> categories,
  }) async {
    final reportContent = generateReportText(
      user: user,
      tasks: tasks,
      categories: categories,
    );
    final fileName = generateFileName();

    if (kIsWeb) {
      downloadTextFileWeb(reportContent, fileName);
      return fileName;
    }

    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsString(reportContent);
    return file.path;
  }

  /// Membagikan berkas .txt melalui Share Sheet (Android) atau Web Share / Download fallback (Web)
  static Future<void> shareReport({
    required UserModel user,
    required List<TaskModel> tasks,
    required List<CategoryModel> categories,
  }) async {
    final reportContent = generateReportText(
      user: user,
      tasks: tasks,
      categories: categories,
    );
    final fileName = generateFileName();

    if (kIsWeb) {
      final bytes = Uint8List.fromList(utf8.encode(reportContent));
      try {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'text/plain', name: fileName)],
            subject: 'Laporan Produktivitas MyPlan - ${user.name}',
            text: 'Berikut adalah laporan produktivitas tugas MyPlan.',
          ),
        );
      } catch (_) {
        // Fallback jika Web Share API tidak tersedia di browser tertentu
        downloadTextFileWeb(reportContent, fileName);
      }
      return;
    }

    final path = await exportReportFile(
      user: user,
      tasks: tasks,
      categories: categories,
    );

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'text/plain')],
        subject: 'Laporan Produktivitas MyPlan - ${user.name}',
        text: 'Berikut adalah laporan produktivitas tugas MyPlan.',
      ),
    );
  }

  /// Salin isi teks laporan ke clipboard
  static Future<void> copyReportToClipboard({
    required UserModel user,
    required List<TaskModel> tasks,
    required List<CategoryModel> categories,
  }) async {
    final reportContent = generateReportText(
      user: user,
      tasks: tasks,
      categories: categories,
    );
    await Clipboard.setData(ClipboardData(text: reportContent));
  }
}
