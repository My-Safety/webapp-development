// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.

import 'package:flutter/material.dart';
import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/src/common/widget/onboarding_layout.dart';
import 'package:mysafety_web/util/extension/extension.dart';

class SelectableChip extends StatelessWidget {
  const SelectableChip({
    super.key,
    this.isSelected = false,
    this.title,
    this.width,
    this.onTap,
  });

  final bool isSelected;
  final String? title;
  final double? width;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(
        color: isSelected ? AppColors.secondary : OnboardingLayout.borderColor,
      ),
    );
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        selected: isSelected,
        child: Material(
          shape: shape,
          color: isSelected
              ? const Color(0xFF201E16)
              : OnboardingLayout.fieldColor,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 62),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isSelected) ...[
                      const Icon(
                        Icons.check_circle,
                        color: AppColors.secondary,
                        size: 17,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        title ?? context.loc.na,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
