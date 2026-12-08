@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mysafety_web/core/model/auth/state/auth_state.dart';
import 'package:mysafety_web/localization/l10n/l10n.dart';
import 'package:mysafety_web/src/features/auth/presentation/provider/auth_provider.dart';
import 'package:mysafety_web/src/features/auth/presentation/screen/login_screen.dart';
import 'package:mysafety_web/src/features/auth/presentation/screen/otp_screen.dart';
import 'package:pinput/pinput.dart';

class _TestAuth extends AuthNotifierProvider {
  _TestAuth(super.ref, AuthState sample) {
    state = sample;
  }

  final submittedPins = <String>[];

  @override
  Future<bool> verifyOtp({required String otp, required String qrId}) async {
    submittedPins.add(otp);
    return false;
  }
}

void main() {
  void setMobileSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(375, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Login tap button requires valid details and terms acceptance', (
    tester,
  ) async {
    setMobileSize(tester);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: S.localizationsDelegates,
          home: LoginScreen(),
        ),
      ),
    );
    final button = find.widgetWithText(FilledButton, 'Login');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    final inputs = find.byType(TextFormField);
    await tester.enterText(inputs.at(0), 'Visitor');
    await tester.enterText(inputs.at(1), '1234567890');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Entering four digits waits for the Verify OTP button', (
    tester,
  ) async {
    setMobileSize(tester);
    late _TestAuth auth;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) {
            auth = _TestAuth(ref, const AuthState(phoneNo: '1234567890'));
            return auth;
          }),
        ],
        child: const MaterialApp(
          localizationsDelegates: S.localizationsDelegates,
          home: OtpScreen(),
        ),
      ),
    );
    final button = find.widgetWithText(FilledButton, 'Verify OTP');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.text('+91 1234567890'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byType(Pinput),
        matching: find.byType(EditableText),
      ),
      '1234',
    );
    await tester.pump();
    expect(auth.submittedPins, isEmpty);

    await tester.tap(button);
    await tester.pump();
    expect(auth.submittedPins, ['1234']);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
