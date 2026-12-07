import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mysafety_web/core/model/base/base_dynamic_response_model.dart';
import 'package:mysafety_web/core/model/profile/state/profile_state.dart';
import 'package:mysafety_web/core/model/resolve_qr/resolve_qr_response_model.dart';
import 'package:mysafety_web/route/navigation_service.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/src/features/vehicle/data/vehicle_remote_repo.dart';
import 'package:mysafety_web/src/features/vehicle/data/vehicle_repo.dart';
import 'package:mysafety_web/src/features/vehicle/presentation/screens/report_accedent_screen.dart';

class _FakeProfileNotifier extends ProfileNotifierProvider {
  _FakeProfileNotifier(super.ref, ProfileState initialState) {
    state = initialState;
  }
}

class _FakeVehicleRepo implements VehicleRepo {
  static const maskedCallMessage =
      'The backend accepted the masked call request.';

  String? maskedCallQrId;
  String? maskedCallPhone2;

  @override
  Future<BaseDynamicResponse<dynamic>> initiateAutoCall({
    required String qrId,
    String? audioCode,
  }) async {
    return BaseDynamicResponse<dynamic>.success();
  }

  @override
  Future<BaseDynamicResponse<dynamic>> initiateMaskedCall({
    required String qrId,
    required String phone2,
  }) async {
    maskedCallQrId = qrId;
    maskedCallPhone2 = phone2;
    return BaseDynamicResponse<dynamic>.success(message: maskedCallMessage);
  }
}

void main() {
  testWidgets('shows typed emergency contacts with masked numbers', (
    tester,
  ) async {
    final vehicleRepo = _FakeVehicleRepo();
    NavigationService.scaffoldMessengerKey =
        GlobalKey<ScaffoldMessengerState>();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const profileState = ProfileState(
      qrId: 'vehicle-qr-id',
      resolveQrResponse: ResolveQrResponseModel(
        vehicle: Vehicle(
          insurance: Insurance(
            companyName: 'Acko General Insurance Limited',
            policyNo: 'POLICY1234',
          ),
          emergencyContacts: [
            EmergencyContact(
              id: 'contact-1',
              name: 'Bhavana',
              mobile: '7674062780',
            ),
            EmergencyContact(
              id: 'contact-2',
              name: 'Prajwl',
              mobile: '9743041358',
            ),
          ],
        ),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileProvider.overrideWith(
            (ref) => _FakeProfileNotifier(ref, profileState),
          ),
          vehicleRemoteRepoProvider.overrideWithValue(vehicleRepo),
        ],
        child: MaterialApp(
          scaffoldMessengerKey: NavigationService.scaffoldMessengerKey,
          home: const ReportAccedentScreen(qrId: 'vehicle-qr-id'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bhavana'), findsOneWidget);
    expect(find.text('Prajwl'), findsOneWidget);
    expect(find.text('+91-****062780'), findsOneWidget);
    expect(find.text('+91-****041358'), findsOneWidget);
    expect(find.text('7674062780'), findsNothing);
    expect(find.text('9743041358'), findsNothing);
    expect(find.text('Police (100)'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('emergency-contact-contact-1')),
        matching: find.byIcon(Icons.phone_outlined),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(vehicleRepo.maskedCallQrId, 'vehicle-qr-id');
    expect(vehicleRepo.maskedCallPhone2, '7674062780');
    expect(find.text(_FakeVehicleRepo.maskedCallMessage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
