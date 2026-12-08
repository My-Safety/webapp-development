// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.
// Created By Adwaith c, 15/12/2025

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/common/widget/onboarding_layout.dart';
import 'package:mysafety_web/src/features/auth/presentation/provider/auth_provider.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/util/enum/otp_loading_enum.dart';
import 'package:mysafety_web/util/extension/extension.dart';
import 'package:mysafety_web/util/location/location_manager.dart';
import 'package:pinput/pinput.dart';

class OtpScreen extends ConsumerStatefulWidget {
  final dynamic rouetArgs;
  const OtpScreen({super.key, this.rouetArgs});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final otpController = TextEditingController();
  Timer? _resendTimer;
  int _secondsRemaining = 30;

  AuthNotifierProvider get _auth => ref.read(authProvider.notifier);
  ProfileNotifierProvider get _profile => ref.read(profileProvider.notifier);

  @override
  void initState() {
    super.initState();
    _startResendTimer();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    _secondsRemaining = 30;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining =
          (deadline.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      setState(() => _secondsRemaining = remaining.clamp(0, 30));
      if (_secondsRemaining == 0) timer.cancel();
    });
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    otpController.dispose();
    super.dispose();
  }

  Future<void> verifyOtp() async {
    if (otpController.text.length != 4 || _auth.isLoading) return;

    try {
      final isVerify = await _auth.verifyOtp(
        otp: otpController.text,
        qrId: _profile.qrId ?? '1833db932dde41c5cbd39e1930330caf',
      );

      if (mounted && isVerify) {
        debugPrint(
          '🟢 OTP Verified - User ID: ${ref.read(authProvider).user?.id}',
        );
        await _handleDoorBellScan();
      }
    } catch (e) {
      debugPrint('OTP verification error: $e');
    }
  }

  Future<void> _handleDoorBellScan() async {
    try {
      ref.read(authProvider.notifier).setLoadingStep =
          OtpLoadingStep.fetchingLocation;

      final location = await LocationManager.getCurrentLocation();
      if (!mounted) return;
      if (location == null) {
        debugPrint('🔴 Unable to get location');
        ref.read(authProvider.notifier).setLoadingStep = OtpLoadingStep.none;
        return;
      }

      ref.read(authProvider.notifier).setLoadingStep = OtpLoadingStep.scanning;

      await _profile.handleDoorBellScan(
        location: LatLng(location.latitude, location.longitude),
        qrId: _profile.qrId ?? '1833db932dde41c5cbd39e1930330caf',
      );

      if (!mounted) return;
      ref.read(authProvider.notifier).setLoadingStep = OtpLoadingStep.none;
      _navigateToSelectOption();
    } catch (e) {
      if (mounted) {
        ref.read(authProvider.notifier).setLoadingStep = OtpLoadingStep.none;
      }
      debugPrint('Doorbell scan error: $e');
    }
  }

  Future<void> resendOtp() async {
    if (_secondsRemaining > 0 ||
        _auth.isLoading ||
        ref.read(authProvider).isSendOtpLoading) {
      return;
    }
    try {
      final profile = ref.read(profileProvider);
      final lang = profile.selectedLanguages?.code?.toString() ?? 'en';

      if (_auth.phoneNo == null) {
        debugPrint('Phone number not available');
        return;
      }

      final sent = await _auth.sendOtp(
        phoneNo: _auth.phoneNo!,
        name: _auth.name!,
        lang: lang,
        qrId: _profile.qrId ?? '1833db932dde41c5cbd39e1930330caf',
      );
      if (mounted && sent) {
        otpController.clear();
        setState(_startResendTimer);
      }
    } catch (e) {
      debugPrint('Resend OTP error: $e');
    }
  }

  void _navigateToSelectOption() {
    final authState = ref.read(authProvider);
    final roomId = _profile.qrScanResponse?.chatRoom?.id;
    final visitorId = authState.user?.id ?? _profile.visitorId;

    debugPrint('🔍 Auth State User: ${authState.user}');
    debugPrint('🔍 Visitor ID: $visitorId');

    final qrId = _profile.qrId ?? '1833db932dde41c5cbd39e1930330caf';
    context.go(
      Uri(
        path: RouteName.selectOptionScreen,
        queryParameters: {
          'roomId': ?roomId,
          'qrId': qrId,
          'visitorId': ?visitorId,
        },
      ).toString(),
    );
  }

  String _loadingMessage(OtpLoadingStep step) {
    return switch (step) {
      OtpLoadingStep.verifying => 'Verifying OTP...',
      OtpLoadingStep.fetchingLocation => 'Getting your location...',
      OtpLoadingStep.scanning => 'Checking in...',
      OtpLoadingStep.none => '',
    };
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isLoading = auth.loadingStep != OtpLoadingStep.none;
    final phone = auth.phoneNo;
    final resendLabel = _secondsRemaining == 0
        ? context.loc.resend
        : 'Resend code in 0:${_secondsRemaining.toString().padLeft(2, '0')}';

    return OnboardingLayout(
      title: context.loc.enter_otp,
      onBack: () {
        if (isLoading) return;
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RouteName.login);
        }
      },
      horizontalPadding: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter 4 digit code that we send to',
            style: OnboardingLayout.headingStyle,
          ),
          if (phone != null && phone.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              '+${auth.selectedCountry.dialCode} $phone',
              style: OnboardingLayout.headingStyle.copyWith(
                color: AppColors.secondary,
              ),
            ),
          ],
          const SizedBox(height: 28),
          LayoutBuilder(
            builder: (context, constraints) {
              final pinTheme = PinTheme(
                width: ((constraints.maxWidth - 36) / 4)
                    .clamp(0, 68)
                    .toDouble(),
                height: 68,
                textStyle: const TextStyle(
                  color: Colors.white,
                  fontFamily: BrandFontFamily.inter,
                  package: BrandConstansts.packageName,
                  fontSize: 24,
                ),
                decoration: BoxDecoration(
                  color: OnboardingLayout.fieldColor,
                  border: Border.all(color: OnboardingLayout.borderColor),
                  borderRadius: BorderRadius.circular(4),
                ),
              );
              return Pinput(
                autofocus: true,
                enabled: !isLoading,
                length: 4,
                controller: otpController,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                autofillHints: const [AutofillHints.oneTimeCode],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => verifyOtp(),
                defaultPinTheme: pinTheme,
                focusedPinTheme: pinTheme.copyDecorationWith(
                  border: Border.all(color: AppColors.secondary),
                ),
              );
            },
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed:
                  _secondsRemaining == 0 &&
                      !isLoading &&
                      !auth.isSendOtpLoading &&
                      phone?.isNotEmpty == true
                  ? resendOtp
                  : null,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.secondary,
                disabledForegroundColor: AppColors.secondary,
                padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
              ),
              child: Text(
                resendLabel,
                style: const TextStyle(decoration: TextDecoration.underline),
              ),
            ),
          ),
          const SizedBox(height: 50),
          OnboardingButton(
            label: isLoading ? _loadingMessage(auth.loadingStep) : 'Verify OTP',
            onPressed:
                otpController.text.length == 4 && phone?.isNotEmpty == true
                ? verifyOtp
                : null,
            loading: isLoading,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
