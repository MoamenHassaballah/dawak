import 'package:dawak/views/views_constants/app_colors.dart';
import 'package:dawak/views/views_constants/app_text_constants.dart';
import 'package:dawak/views/widgets/app_text.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

enum _LanguageChoice { system, arabic, english }

class LanguageSelectionSection extends StatelessWidget {
  const LanguageSelectionSection({super.key});

  _LanguageChoice _currentChoice(BuildContext context) {
    final deviceLanguageCode =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final systemLanguageCode = deviceLanguageCode == 'en' ? 'en' : 'ar';
    if (context.locale.languageCode == systemLanguageCode) {
      return _LanguageChoice.system;
    }
    return context.locale.languageCode == 'ar'
        ? _LanguageChoice.arabic
        : _LanguageChoice.english;
  }

  String _choiceLabel(_LanguageChoice choice) {
    return switch (choice) {
      _LanguageChoice.system => 'languageSystem',
      _LanguageChoice.arabic => 'languageArabic',
      _LanguageChoice.english => 'languageEnglish',
    };
  }

  Future<void> _openLanguagePicker(BuildContext context) async {
    final selected = await showModalBottomSheet<_LanguageChoice>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.stroke,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 16),
              AppText(
                text: 'language',
                style: AppTextConstants.subheadingStyle(sheetContext),
              ),
              const SizedBox(height: 8),
              for (final choice in _LanguageChoice.values)
                RadioListTile<_LanguageChoice>(
                  value: choice,
                  groupValue: _currentChoice(context),
                  activeColor: AppColors.primary,
                  contentPadding: EdgeInsets.zero,
                  title: AppText(text: _choiceLabel(choice)),
                  onChanged: (value) => Navigator.of(sheetContext).pop(value),
                ),
            ],
          ),
        ),
      ),
    );

    if (!context.mounted || selected == null) {
      return;
    }
    switch (selected) {
      case _LanguageChoice.system:
        await context.resetLocale();
      case _LanguageChoice.arabic:
        await context.setLocale(const Locale('ar'));
      case _LanguageChoice.english:
        await context.setLocale(const Locale('en'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        leading: Icon(Icons.language, color: AppColors.primary),
        title: AppText(text: 'language', maxLines: 1),
        subtitle: AppText(
          text: _choiceLabel(_currentChoice(context)),
          color: AppColors.grey,
          maxLines: 1,
        ),
        trailing: Icon(
          Icons.arrow_forward_ios_outlined,
          size: 17,
          color: AppColors.grey,
        ),
        onTap: () => _openLanguagePicker(context),
      ),
    );
  }
}
