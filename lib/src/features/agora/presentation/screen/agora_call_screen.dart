// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.
// Created By Adwaith c, 16/12/2025

// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mysafety_web/core/model/agora/state/agora_state.dart';
import 'package:mysafety_web/core/network/socket/web_socket.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/src/features/agora/presentation/provider/agora_provider.dart';
import 'package:mysafety_web/src/features/agora/presentation/widgets/call_controls.dart';
import 'package:mysafety_web/src/features/agora/presentation/widgets/call_connection_error.dart';
import 'package:mysafety_web/src/features/agora/presentation/widgets/video_grid_view.dart';
import 'dart:async';

class AgoraCallScreen extends ConsumerStatefulWidget {
  final String? bookingId;
  final String? callId;
  final String moduleType;
  final String callType;
  final String role;
  final String visitorId;

  const AgoraCallScreen({
    super.key,
    this.bookingId,
    this.callId,
    this.visitorId = "",
    this.moduleType = 'DoorBell',
    this.callType = 'video',
    this.role = 'visitor',
  });

  @override
  ConsumerState<AgoraCallScreen> createState() => _AgoraCallScreenState();
}

class _AgoraCallScreenState extends ConsumerState<AgoraCallScreen> {
  StreamSubscription? _callEndedSub;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    debugPrint('AgoraCallScreen initState - Setting up listeners');

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final notifier = ref.read(agoraProvider.notifier);

      if (widget.callId != null) {
        await notifier.joinCall(
          role: widget.role,
          callId: widget.callId!,
          visitorId: widget.visitorId,
          callType: widget.callType,
        );
      } else if (widget.bookingId != null && !notifier.isCallInitiated) {
        await notifier.startCall(
          visitorId: widget.visitorId,
          qrId: widget.bookingId!,
          callType: widget.callType,
        );
      }
    });

    debugPrint('Setting up WebSocket call_ended listener');
    _callEndedSub = WebSocketService.callEndedStream.listen((data) async {
      if (!mounted) return;
      final notifier = ref.read(agoraProvider.notifier);
      final callId = notifier.activeCallId;
      if (callId == null || data['callId'] != callId) return;
      await notifier.endCall(skipApiCall: true);
      _navigateBack();
    });
    debugPrint(' WebSocket listener setup complete');
  }

  void _navigateBack() {
    if (_hasNavigated || !mounted) {
      debugPrint(
        '⏭️ Navigation skipped - hasNavigated: $_hasNavigated, mounted: $mounted',
      );
      return;
    }
    _hasNavigated = true;
    debugPrint('🔙 EXECUTING NAVIGATION BACK');
    debugPrint('   canPop: ${context.canPop()}');
    if (context.canPop()) {
      debugPrint('   Using context.pop()');
      context.pop();
    } else {
      debugPrint('   Using context.go() with query params');
      // Fallback: rebuild the full URL with query params so they are preserved
      final qrId = widget.bookingId;
      final visitorId = widget.visitorId;
      final params = <String, String>{};
      if (qrId != null && qrId.isNotEmpty) params['qrId'] = qrId;
      if (visitorId.isNotEmpty) params['visitorId'] = visitorId;
      final query = params.entries.map((e) => '${e.key}=${e.value}').join('&');
      final path = query.isNotEmpty
          ? '${RouteName.selectOptionScreen}?$query'
          : RouteName.selectOptionScreen;
      context.go(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final agoraState = ref.watch(agoraProvider);
    final notifier = ref.read(agoraProvider.notifier);

    ref.listen<AgoraState>(agoraProvider, (previous, next) {
      debugPrint('🔄 STATE CHANGE DETECTED:');
      debugPrint('   Previous isCallActive: ${previous?.isCallActive}');
      debugPrint('   Next isCallActive: ${next.isCallActive}');
      debugPrint('   Next isLoading: ${next.isLoading}');
      debugPrint('   Next error: ${next.error}');

      if (previous?.isCallActive == true &&
          next.isCallActive == false &&
          !next.isLoading &&
          next.error == null) {
        debugPrint('📞 CALL ENDED - isCallActive changed from true to false');
        debugPrint('🔙 Triggering navigation back to select option screen');
        Future.microtask(() {
          _navigateBack();
        });
      }
    });

    if (agoraState.isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    if (agoraState.error case final message?) {
      return CallConnectionError(message: message, onBack: _navigateBack);
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          await notifier.endCall();
          _navigateBack();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            VideoGridView(isVideoCall: widget.callType == 'video'),
            Positioned(
              top: 50,
              left: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: agoraState.isRemoteUserJoined
                            ? Colors.green
                            : Colors.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      agoraState.isRemoteUserJoined
                          ? 'Connected'
                          : 'Connecting...',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              bottom: 50,
              left: 0,
              right: 0,
              child: CallControls(
                isMuted: agoraState.isMuted,
                isVideoEnabled: agoraState.isVideoEnabled,
                callType: widget.callType,
                onMuteToggle: notifier.toggleMute,
                onVideoToggle: notifier.toggleVideo,
                onSwitchCamera: notifier.switchCamera,
                onEndCall: () async {
                  await notifier.endCall();
                  _navigateBack();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _callEndedSub?.cancel();
    super.dispose();
  }
}
