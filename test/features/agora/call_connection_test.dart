@TestOn('browser')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mysafety_web/src/features/agora/presentation/screen/agora_audio_call_screen.dart';
import 'package:mysafety_web/src/features/agora/presentation/screen/agora_call_screen.dart';
import 'package:mysafety_web/src/features/profile/data/profile_remote_repo.dart';

void main() {
  for (final callType in ['audio', 'video']) {
    testWidgets('$callType handles HTTP 201 and keeps a join error visible', (
      tester,
    ) async {
      final requestedPaths = <String>[];
      final screen = callType == 'audio'
          ? const AgoraAudioCallScreen(qrId: 'test-qr', visitorId: 'visitor-1')
          : const AgoraCallScreen(bookingId: 'test-qr', visitorId: 'visitor-1');
      await http.runWithClient(
        () async {
          await tester.pumpWidget(
            ProviderScope(child: MaterialApp(home: screen)),
          );
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 3));
          expect(
            find.text('The call could not be joined. Please try again.'),
            findsOneWidget,
          );
          expect(find.text('Go Back'), findsOneWidget);
        },
        () => MockClient((request) async {
          requestedPaths.add(request.url.path);
          if (request.url.path.endsWith('/start')) {
            expect(jsonDecode(request.body)['callType'], callType);
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'callId': 'call-1',
                  'channelName': 'channel-1',
                },
              }),
              201,
            );
          }
          if (request.url.path.endsWith('/join')) {
            expect(jsonDecode(request.body)['visitorId'], 'visitor-1');
            return http.Response('{"success":false}', 403);
          }
          return http.Response('{"success":true,"data":{}}', 200);
        }),
      );
      expect(requestedPaths, [
        '/api/user/call/agora/start',
        '/api/user/call/agora/call-1/join',
        '/api/user/call/agora/call-1/end',
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'predefined messages requests the module and decodes its title and body',
    () async {
      for (final moduleType in ['DoorBell', 'Vehicle', 'LostFound']) {
        final response = await http.runWithClient(
          () =>
              ProfileRemoteRepo().getPredefinedMessages(moduleType: moduleType),
          () => MockClient((request) async {
            expect(request.url.path, '/api/user/predefinedmsg/messages/list');
            expect(jsonDecode(request.body), {'moduleType': moduleType});
            return http.Response(
              jsonEncode({
                'success': true,
                'data': [
                  {
                    'title': 'Leave at the door',
                    'message': 'Please leave the parcel at the door.',
                    'moduleType': moduleType,
                  },
                ],
              }),
              200,
            );
          }),
        );
        expect(response.data.single.title, 'Leave at the door');
        expect(
          response.data.single.message,
          'Please leave the parcel at the door.',
        );
      }
    },
  );
}
