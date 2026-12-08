@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mysafety_web/core/model/profile/predefined_message/predefined_message_model.dart';
import 'package:mysafety_web/core/model/profile/state/profile_state.dart';
import 'package:mysafety_web/core/model/resolve_qr/resolve_qr_response_model.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/features/auth/presentation/screen/select_option_screen.dart';
import 'package:mysafety_web/src/features/chat/presentation/provider/chat_provider.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';

class _ScanProfile extends ProfileNotifierProvider {
  _ScanProfile(super.ref, ProfileState scan) {
    state = scan;
  }

  @override
  Future<void> resolveQr({required String qrId, LatLng? location}) async {}

  @override
  Future<void> getPredefinedMessages() async {}
}

class _ScanChat extends OneToOneChatController {
  _ScanChat(super.ref);

  @override
  Future<void> connect(String room) async {}
}

Future<void> _openLanding(
  WidgetTester tester,
  ProfileState scan, {
  String? roomId,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(375, 768);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => SelectOptionScreen(roomId: roomId),
      ),
      GoRoute(
        path: RouteName.oneToOneChatScreen,
        builder: (_, state) {
          final message = state.extra as PredefinedMessageModel;
          return Scaffold(body: Text(message.message!));
        },
      ),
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
        oneToOneChatControllerProvider.overrideWith(_ScanChat.new),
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
          predefinedMessages: [
            PredefinedMessageModel(
              title: 'Lights left on',
              message: 'Your lights are on.',
            ),
            PredefinedMessageModel(
              title: 'Flat tyre',
              message: 'Your tyre is flat.',
            ),
          ],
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
        qrId: 'doorbell-qr',
        activeProfileType: 'doorbell',
        predefinedMessages: [
          PredefinedMessageModel(
            title: 'Leave at the door',
            message: 'Please leave the parcel at the door.',
            moduleType: 'DoorBell',
          ),
          PredefinedMessageModel(
            title: 'Guest',
            message: 'A guest has arrived.',
          ),
        ],
        resolveQrResponse: ResolveQrResponseModel(
          doorbell: Doorbell(houseName: 'Villa 74'),
        ),
      ),
    );
    expect(find.text('Villa 74'), findsOneWidget);
    _expectSameRow(tester, 'Leave at the door', 'Guest');
    expect(find.text('Please leave the parcel at the door.'), findsNothing);
    expect(find.text('Report Accident'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Lost and Found shows API titles and passes the body to chat', (
    tester,
  ) async {
    await _openLanding(
      tester,
      const ProfileState(
        qrId: 'lostfound-qr',
        activeProfileType: 'lostfound',
        predefinedMessages: [
          PredefinedMessageModel(
            title: 'At the front desk',
            message: 'I left the item at the front desk.',
          ),
          PredefinedMessageModel(
            title: 'With security',
            message: 'The building security team has the item.',
          ),
        ],
        resolveQrResponse: ResolveQrResponseModel(
          lostfound: LostFound(itemName: 'Trolley'),
        ),
      ),
      roomId: 'lostfound-room',
    );
    expect(find.textContaining('You found Trolley.'), findsOneWidget);
    expect(find.text('Where is it now?'), findsOneWidget);
    _expectSameRow(tester, 'At the front desk', 'With security');
    expect(find.text('With me'), findsNothing);
    expect(find.text('At reception'), findsNothing);
    expect(find.text('Left where I found it'), findsNothing);
    expect(find.text('The building security team has the item.'), findsNothing);
    expect(find.text('Video call'), findsOneWidget);
    await tester.tap(find.text('With security'));
    await tester.pumpAndSettle();
    expect(
      find.text('The building security team has the item.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
