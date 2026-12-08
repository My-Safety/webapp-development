@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mysafety_web/core/model/profile/state/profile_state.dart';
import 'package:mysafety_web/core/model/resolve_qr/resolve_qr_response_model.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/features/auth/presentation/screen/select_option_screen.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';

class _ScanProfile extends ProfileNotifierProvider {
  _ScanProfile(super.ref, ProfileState scan) {
    state = scan;
  }

  @override
  Future<void> resolveQr({required String qrId, LatLng? location}) async {}

  @override
  Future<void> getPredefinedMessages({required String qrId}) async {}
}

Future<void> _openLanding(WidgetTester tester, ProfileState scan) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(375, 768);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SelectOptionScreen()),
      GoRoute(
        path: RouteName.reportAccedent,
        builder: (_, state) => Scaffold(
          body: Text("Report for ${state.uri.queryParameters['qrId']}"),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        profileProvider.overrideWith((ref) => _ScanProfile(ref, scan)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectSameRow(WidgetTester tester, String left, String right) {
  final first = tester.getCenter(find.text(left));
  final second = tester.getCenter(find.text(right));
  expect(first.dy, closeTo(second.dy, 1));
  expect(first.dx, lessThan(second.dx));
}

void main() {
  testWidgets(
    'Vehicle shows the masked plate, problem grid and Report action',
    (tester) async {
      await _openLanding(
        tester,
        const ProfileState(
          qrId: 'vehicle-qr',
          activeProfileType: 'vehicle',
          resolveQrResponse: ResolveQrResponseModel(
            vehicle: Vehicle(
              color: 'Blue',
              vehicleType: 'SUV',
              vehicleNumber: 'KA34AB7782',
            ),
          ),
        ),
      );
      expect(find.text('Blue SUV · KA 34 •• 7782'), findsOneWidget);
      _expectSameRow(tester, 'Lights left on', 'Flat tyre');
      await tester.tap(find.text('Report Accident'));
      await tester.pumpAndSettle();
      expect(find.text('Report for vehicle-qr'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Doorbell shows the house and the two-column choice grid', (
    tester,
  ) async {
    await _openLanding(
      tester,
      const ProfileState(
        activeProfileType: 'doorbell',
        resolveQrResponse: ResolveQrResponseModel(
          doorbell: Doorbell(houseName: 'Villa 74'),
        ),
      ),
    );
    expect(find.text('Villa 74'), findsOneWidget);
    _expectSameRow(tester, 'Delivery', 'Guest');
    expect(find.text('Neighbour'), findsOneWidget);
    expect(find.text('Report Accident'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lost and Found retains the item and location choices', (
    tester,
  ) async {
    await _openLanding(
      tester,
      const ProfileState(
        activeProfileType: 'lostfound',
        resolveQrResponse: ResolveQrResponseModel(
          lostfound: LostFound(itemName: 'Trolley'),
        ),
      ),
    );
    expect(find.textContaining('You found Trolley.'), findsOneWidget);
    _expectSameRow(tester, 'With me', 'With security');
    _expectSameRow(tester, 'At reception', 'Left where I found it');
    expect(find.text('Video call'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
