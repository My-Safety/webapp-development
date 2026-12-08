// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/common/widget/onboarding_layout.dart';
import 'package:mysafety_web/src/features/auth/presentation/provider/auth_provider.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/util/assets/assets.dart';
import 'package:mysafety_web/util/extension/extension.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    _name.text = auth.name ?? '';
    _phone.text = auth.phoneNo ?? '';
  }

  @override
  void dispose() {
    _phone.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final auth = ref.read(authProvider);
    if (auth.isSendOtpLoading ||
        !auth.isTermsAccepted ||
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final profile = ref.read(profileProvider);
    final sent = await ref
        .read(authProvider.notifier)
        .sendOtp(
          phoneNo: _phone.text.trim(),
          name: _name.text.trim(),
          lang: profile.selectedLanguages?.code?.toString() ?? 'en',
          qrId: profile.qrId ?? '1833db932dde41c5cbd39e1930330caf',
        );
    if (mounted && sent) context.push(RouteName.otp);
  }

  InputDecoration _inputDecoration(String hint) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(7),
      borderSide: const BorderSide(color: OnboardingLayout.borderColor),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: OnboardingLayout.muted),
      fillColor: OnboardingLayout.fieldColor,
      filled: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: AppColors.secondary),
      ),
      border: border,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final notifier = ref.read(authProvider.notifier);
    final country = auth.selectedCountry;
    final canSubmit =
        auth.isTermsAccepted &&
        _name.text.trim().isNotEmpty &&
        _phone.text.length >= country.minLength;
    const inputStyle = TextStyle(color: Colors.white, fontSize: 16);

    return OnboardingLayout(
      child: Padding(
        padding: const EdgeInsets.only(top: 52, bottom: 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox(
                  width: 116,
                  height: 70,
                  child: ClipRect(
                    child: OverflowBox(
                      minHeight: 116,
                      maxHeight: 116,
                      child: Image.asset(
                        Assets.landingLogo,
                        width: 116,
                        height: 116,
                        fit: BoxFit.contain,
                        semanticLabel: 'MySafety',
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 52),
              Text(context.loc.name, style: OnboardingLayout.headingStyle),
              const SizedBox(height: 14),
              TextFormField(
                controller: _name,
                enabled: !auth.isSendOtpLoading,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                style: inputStyle,
                decoration: _inputDecoration('Write your name'),
                validator: (value) => value?.trim().isNotEmpty == true
                    ? null
                    : context.loc.please_enter_your_name,
                onChanged: (value) => notifier.setName = value.trim(),
              ),
              const SizedBox(height: 16),
              const Text('Phone number', style: OnboardingLayout.headingStyle),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                enabled: !auth.isSendOtpLoading,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                textInputAction: TextInputAction.done,
                style: inputStyle,
                decoration: _inputDecoration('Write your phone no.'),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(country.maxLength),
                ],
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return context.loc.please_enter_phone_number;
                  }
                  return value.length < country.minLength
                      ? context.loc.phone_number_not_valid
                      : null;
                },
                onChanged: (value) {
                  notifier.setPhoneNumber = value;
                  notifier.setIsEnteredPhone =
                      value.length >= country.minLength;
                },
                onFieldSubmitted: (_) {
                  if (canSubmit) _sendOtp();
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 13,
                    color: OnboardingLayout.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      context.loc.your_information_is_secure_protected,
                      style: const TextStyle(
                        color: OnboardingLayout.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 56),
              CheckboxListTile(
                value: auth.isTermsAccepted,
                onChanged: auth.isSendOtpLoading
                    ? null
                    : (value) {
                        notifier.setIsTermsAccepted = value ?? false;
                      },
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: AppColors.secondary,
                checkColor: Colors.black,
                contentPadding: EdgeInsets.zero,
                dense: true,
                minTileHeight: 36,
                title: Text(
                  context.loc.i_understand_and_accept_the_terms_conditions,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
              const SizedBox(height: 16),
              OnboardingButton(
                label: context.loc.login,
                loading: auth.isSendOtpLoading,
                onPressed: canSubmit ? _sendOtp : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
