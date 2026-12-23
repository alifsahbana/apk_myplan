import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/motion_system.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../providers/language_provider.dart';
import '../providers/task_provider.dart';
import '../theme/app_theme.dart';

const List<String> kCategoryColors = [
  '#42BCEB', // Biru Muda
  '#087FA8', // Biru Tua
  '#16865C', // Hijau
  '#D49A24', // Emas
  '#F28C45', // Oranye
  '#8C70D6', // Ungu
  '#C53D4B', // Merah
];

/// Menampilkan dialog tambah kategori yang dapat diakses dari Beranda,
/// Modal Tambah Tugas, maupun halaman Profil.
Future<void> showAddCategoryDialog(
  BuildContext context, {
  ValueChanged<CategoryModel>? onCreated,
}) {
  return AppMotion.showAppDialog<void>(
    context: context,
    builder: (ctx) => _AddCategoryDialog(onCreated: onCreated),
  );
}

class _AddCategoryDialog extends StatefulWidget {
  final ValueChanged<CategoryModel>? onCreated;

  const _AddCategoryDialog({this.onCreated});

  @override
  State<_AddCategoryDialog> createState() => _AddCategoryDialogState();
}

class _AddCategoryDialogState extends State<_AddCategoryDialog> {
  final TextEditingController _controller = TextEditingController();
  String _selectedColor = kCategoryColors.first;
  String? _errorMessage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final lang = context.read<LanguageProvider>().currentLocale;
    final taskProv = context.read<TaskProvider>();
    final name = _controller.text.trim();

    if (name.isEmpty) {
      setState(() => _errorMessage = AppLocalizations.tr('errCategoryEmpty', lang));
      return;
    }
    if (taskProv.isCategoryNameDuplicate(name)) {
      setState(() => _errorMessage = AppLocalizations.tr('errCategoryExists', lang));
      return;
    }

    final success = await taskProv.addCategory(name, colorHex: _selectedColor);
    if (!success || !mounted) return;

    final newCat = taskProv.categories.lastWhere(
      (c) => c.name.toLowerCase() == name.toLowerCase(),
      orElse: () => taskProv.categories.last,
    );
    Navigator.of(context).pop();
    widget.onCreated?.call(newCat);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>().currentLocale;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        AppLocalizations.tr('addCategory', lang),
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            onChanged: (_) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
            },
            decoration: InputDecoration(
              hintText: lang == 'en'
                  ? 'Category Name (e.g. Shopping)'
                  : 'Nama Kategori (e.g. Belanja)',
              filled: true,
              fillColor: AppColors.background,
              errorText: _errorMessage,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          Text(
            AppLocalizations.tr('categoryColor', lang),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: kCategoryColors.map((hex) {
              final color = Color(int.parse(hex.replaceFirst('#', '0xFF')));
              final isSelected = _selectedColor == hex;
              return GestureDetector(
                onTap: () => setState(() => _selectedColor = hex),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? Colors.black : Colors.white,
                      width: isSelected ? 2.5 : 1.5,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.4),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              );
            }).toList(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            AppLocalizations.tr('cancel', lang),
            style: const TextStyle(color: AppColors.textMuted),
          ),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.secondaryDarkBlue,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(
            AppLocalizations.tr('save', lang),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
