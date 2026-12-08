// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/common/widget/onboarding_layout.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/util/assets/assets.dart';
import 'package:mysafety_web/util/extension/extension.dart';

class FetchLocation extends ConsumerWidget {
  const FetchLocation({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileProvider);
    final address = state.addressModel?.address?.trim();
    final hasAddress = address?.isNotEmpty == true;

    return OnboardingLayout(
      footer: OnboardingButton(
        label: 'Continue',
        onPressed: hasAddress && !state.isAddressLoading
            ? () => context.push(RouteName.selectLanguageScreen)
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 144, bottom: 24),
        child: Column(
          children: [
            Image.asset(Assets.fetchLocationIcon, width: 40, height: 76),
            const SizedBox(height: 30),
            Text(context.loc.address, style: OnboardingLayout.headingStyle),
            const SizedBox(height: 10),
            if (state.isAddressLoading) ...[
              Text(context.loc.fetching_your_location),
              const SizedBox(height: 16),
              const CircularProgressIndicator(color: AppColors.secondary),
            ] else
              Text(
                hasAddress ? address! : 'Unable to get location',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: hasAddress ? Colors.white : AppColors.red,
                  fontSize: 14,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
