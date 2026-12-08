// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/core/model/profile/languages/languages_response_model.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/common/widget/onboarding_layout.dart';
import 'package:mysafety_web/src/common/widget/selectable_chip.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/util/extension/extension.dart';

class SelectLanguageScreen extends ConsumerStatefulWidget {
  const SelectLanguageScreen({super.key});

  @override
  ConsumerState<SelectLanguageScreen> createState() =>
      _SelectLanguageScreenState();
}

class _SelectLanguageScreenState extends ConsumerState<SelectLanguageScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(profileProvider).languages.isEmpty) {
        _loadLanguages();
      }
    });
  }

  Future<void> _loadLanguages() async {
    final notifier = ref.read(profileProvider.notifier);
    await notifier.getLanguages();
    if (!mounted || notifier.selectedLanguages != null) return;
    final english = notifier.globalLanguages
        .where((language) => language.code?.toLowerCase() == 'en')
        .firstOrNull;
    if (english != null) notifier.setSelectedLanguage = english;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileProvider);
    final notifier = ref.read(profileProvider.notifier);

    return OnboardingLayout(
      title: context.loc.select_language,
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RouteName.fetchLocation);
        }
      },
      footer: OnboardingButton(
        label: 'Set Your Language',
        onPressed:
            state.selectedLanguages == null || state.isLanguageListLoading
            ? null
            : () => context.push(RouteName.login),
      ),
      child: state.isLanguageListLoading
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.secondary),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state.globalLanguages.isNotEmpty)
                  _LanguageSection(
                    title: context.loc.international_language,
                    languages: state.globalLanguages,
                    selected: state.selectedLanguages,
                    onSelect: (language) =>
                        notifier.setSelectedLanguage = language,
                  ),
                if (state.globalLanguages.isNotEmpty &&
                    state.localLanguages.isNotEmpty)
                  const SizedBox(height: 36),
                if (state.localLanguages.isNotEmpty)
                  _LanguageSection(
                    title: context.loc.regional_language,
                    languages: state.localLanguages,
                    selected: state.selectedLanguages,
                    onSelect: (language) =>
                        notifier.setSelectedLanguage = language,
                  ),
                if (state.globalLanguages.isEmpty &&
                    state.localLanguages.isEmpty) ...[
                  const Text(
                    'Unable to load languages.',
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: _loadLanguages,
                    child: const Text('Try again'),
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
    );
  }
}

class _LanguageSection extends StatelessWidget {
  const _LanguageSection({
    required this.title,
    required this.languages,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final List<LanguagesResponseModel> languages;
  final LanguagesResponseModel? selected;
  final ValueChanged<LanguagesResponseModel> onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: OnboardingLayout.headingStyle),
      const SizedBox(height: 20),
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 16,
          runSpacing: 24,
          children: [
            for (final language in languages)
              SelectableChip(
                width: (constraints.maxWidth - 16) / 2,
                title: language.name,
                isSelected: language == selected,
                onTap: () => onSelect(language),
              ),
          ],
        ),
      ),
    ],
  );
}
