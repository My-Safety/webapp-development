// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.
// Created By Adwaith c, 16/12/2025

import 'dart:async';
import 'dart:js_interop';
import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mysafety_web/core/model/agora/request/agora_join_call_request_model.dart';
import 'package:mysafety_web/core/model/agora/response/agora_start_call_response_model.dart';
import 'package:mysafety_web/core/model/agora/response/agora_token_response_model.dart';
import 'package:mysafety_web/core/model/agora/request/agora_start_call_request_model.dart';
import 'package:mysafety_web/core/model/agora/request/agora_token_request_model.dart';
import 'package:mysafety_web/core/model/agora/state/agora_state.dart';
import 'package:mysafety_web/core/network/network_status.dart';
import 'package:mysafety_web/src/features/agora/data/agora_remote_repo.dart';
import 'package:mysafety_web/src/features/agora/data/agora_web_interop.dart';

// Mobile only imports
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:permission_handler/permission_handler.dart';

// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

final agoraProvider = StateNotifierProvider<AgoraNotifierProvider, AgoraState>(
  (ref) => AgoraNotifierProvider(ref),
);

class AgoraNotifierProvider extends StateNotifier<AgoraState> {
  AgoraNotifierProvider(this.ref) : super(const AgoraState());

  final Ref ref;
  RtcEngine? _engine; // Mobile only
  IAgoraRTCClient? _webClient; // Web only
  ILocalAudioTrack? _localAudioTrack; // Web audio track
  ILocalVideoTrack? _localVideoTrack; // Web video track
  final Map<int, IRemoteVideoTrack> _remoteVideoTracks = {};
  Timer? _tokenRefreshTimer;
  Timer? _callDurationTimer;
  String _currentCallType = 'audio';
  bool _isDisposed = false;
  bool _endingCall = false;
  String? _activeCallId;
  bool get isCallInitiated => state.isCallInitiated;
  String? get activeCallId => _activeCallId;
  AgoraStartCallResponseModel? get startCallData => state.startCallData;
  AgoraTokenResponseModel? get joinCallData => state.joinCallData;

  RtcEngine? get engine => _engine;
  ILocalVideoTrack? get localVideoTrack => _localVideoTrack;
  Map<int, IRemoteVideoTrack> get remoteVideoTracks => _remoteVideoTracks;
  bool get isCallActive => state.isCallActive;
  bool get isMuted => state.isMuted;
  bool get isVideoEnabled => state.isVideoEnabled;
  List<int> get remoteUsers => state.remoteUsers;

  bool get _isWeb => kIsWeb;
  Future<bool> requestPermissions() async {
    if (_isWeb) {
      return true;
    }

    Map<Permission, PermissionStatus> permissions = await [
      Permission.camera,
      Permission.microphone,
    ].request();

    return permissions[Permission.camera] == PermissionStatus.granted &&
        permissions[Permission.microphone] == PermissionStatus.granted;
  }

  Future<bool> startCall({
    required String qrId,
    required String callType,
    required String visitorId,
  }) async {
    if (_endingCall || state.isLoading || state.isCallInitiated) return false;
    _currentCallType = callType.trim().toLowerCase();
    state = const AgoraState(isLoading: true, isCallInitiated: true);
    try {
      if (!await requestPermissions()) {
        state = const AgoraState(
          error: 'Allow microphone and camera access to call.',
        );
        return false;
      }
      final response = await ref
          .read(agoraRemoteRepoProvider)
          .startCall(
            request: AgoraStartCallRequestModel(
              callType: _currentCallType,
              qrId: qrId,
            ),
          );
      final call = response.data;
      if (response.success != ActionStatus.success.code ||
          call is! AgoraStartCallResponseModel ||
          call.callId.trim().isEmpty) {
        state = const AgoraState(
          error: 'The call could not be started. Please try again.',
        );
        return false;
      }
      state = state.copyWith(startCallData: call, isVideoEnabled: _isVideoCall);
      return await joinCall(
        role: 'visitor',
        callId: call.callId,
        visitorId: visitorId,
        callType: _currentCallType,
      );
    } catch (error) {
      debugPrint('Agora start failed: $error');
      state = const AgoraState(
        error: 'The call could not be started. Please try again.',
      );
      return false;
    }
  }

  Future<void> declineCall(String callId) async {
    try {
      await ref.read(agoraRemoteRepoProvider).endCall(callId: callId);
      state = state.copyWith(isCallInitiated: false);
    } catch (e) {
      // debugPrint(' Error declining call: $e');
    }
  }

  Future<bool> joinCall({
    required String role,
    required String callId,
    required String visitorId,
    String? callType,
  }) async {
    if (_endingCall) return false;
    final isOutgoingCall = state.startCallData?.callId == callId;
    _activeCallId = callId;
    try {
      _currentCallType =
          (callType ?? state.startCallData?.callType ?? _currentCallType)
              .trim()
              .toLowerCase();
      state = state.copyWith(
        isLoading: true,
        isCallInitiated: true,
        isVideoEnabled: _isVideoCall,
        error: null,
      );

      final response = await ref
          .read(agoraRemoteRepoProvider)
          .joinCall(
            callId: callId,
            request: AgoraJoinCallRequestModel(
              role: role,
              visitorId: visitorId.isEmpty || visitorId == 'null'
                  ? null
                  : visitorId,
            ),
          );

      if (_activeCallId != callId || _endingCall) return false;
      final credentials = response.data;
      if (response.success == ActionStatus.success.code &&
          credentials is AgoraTokenResponseModel) {
        state = state.copyWith(
          joinCallData: credentials,
          tokenData: credentials,
        );

        await _initializeAgoraEngine();

        if (_activeCallId != callId || _endingCall) return false;
        await _joinChannel();
        if (_activeCallId != callId || _endingCall) return false;

        _startTokenRefreshTimer();

        _startCallDurationMonitor();

        if (_activeCallId != callId || _endingCall) return false;
        state = state.copyWith(isLoading: false);
        return true;
      }

      await endCall(
        skipApiCall: !isOutgoingCall,
        failure: 'The call could not be joined. Please try again.',
      );
      return false;
    } catch (e) {
      debugPrint('Agora join failed: $e');
      if (_activeCallId != callId || _endingCall) return false;
      final error = e.toString().toLowerCase();
      await endCall(
        skipApiCall: !isOutgoingCall,
        failure: error.contains('permission') || error.contains('notallowed')
            ? 'Allow microphone or camera access in your browser and try again.'
            : 'The call could not be connected. Check your connection and try again.',
      );
      return false;
    }
  }

  Future<void> _initializeAgoraEngine() async {
    if (state.tokenData?.appId == null || state.tokenData!.appId.isEmpty) {
      final error = 'Invalid Agora App ID - tokenData is null or empty';
      debugPrint(' $error');
      state = state.copyWith(error: error);
      throw Exception(error);
    }

    if (_isWeb) {
      await _initializeWebEngine();
    } else {
      await _initializeMobileEngine();
    }
  }

  Future<void> _initializeWebEngine() async {
    try {
      await _loadAgoraWebSdk();

      state = state.copyWith(isWebSdkLoaded: true);
    } catch (e) {
      // debugPrint(' Web SDK initialization error: $e');
      rethrow;
    }
  }

  Future<void> _loadAgoraWebSdk() {
    final completer = Completer<void>();

    final script =
        (web.document.createElement('script') as web.HTMLScriptElement);
    script.src = 'https://download.agora.io/sdk/release/AgoraRTC_N.js';
    script.async = true;

    script.onload = ((JSAny event) {
      completer.complete();
    }).toJS;

    script.onerror = ((JSAny event) {
      completer.completeError('Failed to load Agora Web SDK');
    }).toJS;

    web.document.head?.appendChild(script);
    return completer.future;
  }

  Future<void> _initializeMobileEngine() async {
    _engine = createAgoraRtcEngine();
    await _engine!.initialize(
      RtcEngineContext(
        appId: state.tokenData!.appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
        audioScenario: AudioScenarioType.audioScenarioDefault,
      ),
    );

    _engine!.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          state = state.copyWith(isCallActive: true);
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          state = state.copyWith(
            remoteUsers: [...state.remoteUsers, remoteUid],
            isRemoteUserJoined: true,
          );
        },
        onUserOffline:
            (
              RtcConnection connection,
              int remoteUid,
              UserOfflineReasonType reason,
            ) {
              final updatedUsers = state.remoteUsers
                  .where((uid) => uid != remoteUid)
                  .toList();
              state = state.copyWith(
                remoteUsers: updatedUsers,
                isRemoteUserJoined: updatedUsers.isNotEmpty,
              );
            },
        onTokenPrivilegeWillExpire: (RtcConnection connection, String token) {
          _refreshToken();
        },
        onError: (ErrorCodeType err, String msg) {
          state = state.copyWith(error: 'Connection error: $msg');
        },
      ),
    );

    await _engine!.enableAudio();

    // Only enable video for video calls
    if (_isVideoCall) {
      await _engine!.enableVideo();
      state = state.copyWith(isVideoEnabled: true);
    } else {
      await _engine!.disableVideo();
    }

    await _engine!.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
  }

  Future<void> _joinChannel() async {
    try {
      final appId = state.tokenData?.appId.trim();
      final token = state.tokenData?.agoraToken.trim();
      final channel = state.tokenData?.channelName.trim();
      final uid = state.tokenData?.uid;

      if (appId == null || appId.isEmpty) {
        throw Exception('Invalid AppId: null or empty');
      }
      if (token == null || token.isEmpty) {
        throw Exception('Invalid token: null or empty');
      }
      if (channel == null || channel.isEmpty) {
        throw Exception('Invalid channel: null or empty');
      }
      if (uid == null) {
        throw Exception('Invalid UID: null');
      }

      if (_isWeb) {
        await _joinChannelWeb(appId, token, channel, uid);
      } else {
        await _joinChannelMobile(appId, token, channel, uid);
      }
    } catch (e) {
      // debugPrint('Join channel error: $e');
      rethrow;
    }
  }

  Future<void> _joinChannelWeb(
    String appId,
    String token,
    String channel,
    int uid,
  ) async {
    try {
      _isDisposed = false;

      final isVideoCall = _isVideoCall;
      debugPrint('Video call enabled: $isVideoCall');
      debugPrint('Call type: $_currentCallType');

      // Create Agora client
      _webClient =
          agoraRTC.createClient(ClientConfig(mode: 'rtc', codec: 'vp8'))
              as IAgoraRTCClient;

      _webClient!.on(
        'user-published',
        ((JSAny user, JSAny mediaType) {
          if (_isDisposed || _webClient == null) {
            return;
          }
          try {
            final type = (mediaType as JSString).toDart;
            final remoteUser = user as IAgoraRTCRemoteUser;
            final uid = (remoteUser.uid as JSNumber).toDartInt;

            // Automatically subscribe to audio
            Future(() async {
              if (_isDisposed || _webClient == null) return;
              try {
                await _webClient!.subscribe(user, mediaType).toDart;

                // Play remote audio track
                if (type == 'audio') {
                  final audioTrack = remoteUser.audioTrack;
                  if (audioTrack != null) {
                    audioTrack.play();
                  }
                }

                if (_isDisposed) return;

                if (type == 'video') {
                  await Future.delayed(const Duration(milliseconds: 100));
                  if (_isDisposed) return;

                  final videoTrack = remoteUser.videoTrack;
                  if (videoTrack != null) {
                    _remoteVideoTracks[uid] = videoTrack;
                    // Force UI rebuild
                    if (!_isDisposed) {
                      state = state.copyWith(
                        remoteUsers: [...state.remoteUsers],
                      );
                    }
                  }
                }

                if (!_isDisposed && !state.remoteUsers.contains(uid)) {
                  state = state.copyWith(
                    isRemoteUserJoined: true,
                    remoteUsers: [...state.remoteUsers, uid],
                  );
                }
              } catch (e) {
                // debugPrint('Error in subscribe: $e');
              }
            });
          } catch (e) {
            // debugPrint('⚠️ Error handling user-published: $e');
          }
        }).toJS,
      );

      _webClient!.on(
        'user-unpublished',
        ((JSAny user, JSAny mediaType) {
          if (_isDisposed || _webClient == null) return;
          try {
            final remoteUser = user as IAgoraRTCRemoteUser;
            final uid = (remoteUser.uid as JSNumber).toDartInt;
            final type = (mediaType as JSString).toDart;

            if (type == 'video') {
              _remoteVideoTracks.remove(uid);
              if (!_isDisposed) {
                // Force UI rebuild by creating new list
                state = state.copyWith(remoteUsers: [...state.remoteUsers]);
              }
            }
          } catch (e) {
            // debugPrint('Error handling user-unpublished: $e');
          }
        }).toJS,
      );

      _webClient!.on(
        'user-left',
        ((JSAny user) {
          if (_isDisposed || _webClient == null) return;
          try {
            final remoteUser = user as IAgoraRTCRemoteUser;
            final uid = (remoteUser.uid as JSNumber).toDartInt;

            _remoteVideoTracks.remove(uid);
            if (!_isDisposed) {
              final updatedUsers = state.remoteUsers
                  .where((u) => u != uid)
                  .toList();
              state = state.copyWith(
                remoteUsers: updatedUsers,
                isRemoteUserJoined: updatedUsers.isNotEmpty,
              );
            }
          } catch (e) {
            // debugPrint('Error handling user-left: $e');
          }
        }).toJS,
      );

      // Create audio track
      final audioTrack = await agoraRTC.createMicrophoneAudioTrack().toDart;
      _localAudioTrack = audioTrack as ILocalAudioTrack?;

      if (_localAudioTrack == null) {
        throw Exception('Failed to create audio track');
      }

      // Create video track for video calls
      if (isVideoCall) {
        debugPrint('Creating video track...');
        final videoTrack = await agoraRTC.createCameraVideoTrack().toDart;
        _localVideoTrack = videoTrack as ILocalVideoTrack?;

        if (_localVideoTrack == null) {
          throw Exception('Failed to create video track');
        }
        debugPrint('Video track created successfully');
      }

      // Join channel
      await _webClient!.join(appId, channel, token, uid.toJS).toDart;
      debugPrint('Joined channel, setting state...');

      // Publish audio track
      final audioJS = (_localAudioTrack as JSAny);
      await _webClient!.publish(audioJS).toDart;
      debugPrint('Audio track published');

      // Publish video track for video calls
      if (isVideoCall && _localVideoTrack != null) {
        final videoJS = (_localVideoTrack as JSAny);
        await _webClient!.publish(videoJS).toDart;
        debugPrint('Video track published');
      }
      state = state.copyWith(isCallActive: true, isVideoEnabled: isVideoCall);
    } catch (e) {
      // debugPrint('Web join error: $e');
      state = state.copyWith(error: 'Failed to join web call: $e');
      rethrow;
    }
  }

  Future<void> _joinChannelMobile(
    String appId,
    String token,
    String channel,
    int uid,
  ) async {
    final isVideoCall = _isVideoCall;

    await _engine!.joinChannel(
      token: token,
      channelId: channel,
      uid: uid,
      options: ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        publishMicrophoneTrack: true,
        publishCameraTrack: isVideoCall,
        autoSubscribeAudio: true,
        autoSubscribeVideo: isVideoCall,
      ),
    );
  }

  void _startTokenRefreshTimer() {
    _tokenRefreshTimer?.cancel();
    // Refresh token every 5 minutes (before 10-minute dev token expiration)
    _tokenRefreshTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      _refreshToken();
    });
  }

  void _startCallDurationMonitor() {
    if (state.startCallData?.endsAt == null) return;

    final endsAt = DateTime.tryParse(state.startCallData!.endsAt);
    if (endsAt == null) return;
    final now = DateTime.now();
    final remainingDuration = endsAt.difference(now);

    if (remainingDuration.isNegative) {
      endCall();
      return;
    }

    _callDurationTimer?.cancel();
    _callDurationTimer = Timer(remainingDuration, () {
      endCall();
    });
  }

  Future<void> _refreshToken() async {
    if (state.startCallData == null) return;

    try {
      final tokenResult = await ref
          .read(agoraRemoteRepoProvider)
          .generateToken(
            callId: state.startCallData!.callId,
            request: AgoraTokenRequestModel(uid: state.tokenData!.uid),
          );

      if (tokenResult.success == ActionStatus.success.code) {
        state = state.copyWith(tokenData: tokenResult.data);
        await _engine!.renewToken(tokenResult.data!.agoraToken);
      }
    } catch (e) {
      // debugPrint('Token refresh failed: $e');
    }
  }

  Future<void> toggleMute() async {
    try {
      final newMuteState = !state.isMuted;

      if (_isWeb) {
        if (_localAudioTrack != null) {
          _localAudioTrack!.setEnabled(!newMuteState);
        }
      } else {
        if (_engine == null) return;
        await _engine!.muteLocalAudioStream(newMuteState);
      }

      state = state.copyWith(isMuted: newMuteState);
    } catch (e) {
      // debugPrint('Error toggling mute: $e');
    }
  }

  Future<void> toggleVideo() async {
    try {
      final newVideoState = !state.isVideoEnabled;

      if (_isWeb) {
        if (newVideoState) {
          // Enable video - create and publish track if not exists
          if (_localVideoTrack == null) {
            final videoTrack = await agoraRTC.createCameraVideoTrack().toDart;
            _localVideoTrack = videoTrack as ILocalVideoTrack?;

            if (_localVideoTrack != null && _webClient != null) {
              final videoJS = (_localVideoTrack as JSAny);
              await _webClient!.publish(videoJS).toDart;
            }
          } else {
            _localVideoTrack!.setEnabled(true);
          }
        } else {
          // Disable video
          if (_localVideoTrack != null) {
            _localVideoTrack!.setEnabled(false);
          }
        }

        // Force UI rebuild by updating state
        state = state.copyWith(
          isVideoEnabled: newVideoState,
          remoteUsers: [...state.remoteUsers],
        );
      } else {
        if (_engine == null) return;
        await _engine!.muteLocalVideoStream(!newVideoState);
        state = state.copyWith(isVideoEnabled: newVideoState);
      }
    } catch (e) {
      // debugPrint('Error toggling video: $e');
    }
  }

  Future<void> switchCamera() async {
    try {
      if (_isWeb) {
        // debugPrint('Camera switching not available on Web');
        return;
      }

      if (_engine == null) return;
      await _engine!.switchCamera();
      state = state.copyWith(isFrontCamera: !state.isFrontCamera);
    } catch (e) {
      // debugPrint('Error switching camera: $e');
    }
  }

  Future<void> toggleSpeaker() async {
    try {
      final newSpeakerState = !state.isSpeakerOn;

      if (_isWeb) {
        // debugPrint('Speaker toggle not needed on Web');
      } else {
        if (_engine == null) return;
        await _engine!.setEnableSpeakerphone(newSpeakerState);
      }

      state = state.copyWith(isSpeakerOn: newSpeakerState);
    } catch (e) {
      // debugPrint('Error toggling speaker: $e');
    }
  }

  bool get _isVideoCall => _currentCallType == 'video';

  Future<void> endCall({bool skipApiCall = false, String? failure}) async {
    if (_endingCall) return;
    _endingCall = true;
    final callId = _activeCallId ?? state.startCallData?.callId;
    try {
      _isDisposed = true;
      _tokenRefreshTimer?.cancel();
      _callDurationTimer?.cancel();

      if (_isWeb) {
        // Unpublish tracks first
        try {
          if (_webClient != null) {
            if (_localAudioTrack != null) {
              await _webClient!.unpublish(_localAudioTrack as JSAny).toDart;
            }
            if (_localVideoTrack != null) {
              await _webClient!.unpublish(_localVideoTrack as JSAny).toDart;
            }
          }
        } catch (e) {
          // debugPrint('Error unpublishing tracks: $e');
        }

        // Close tracks
        try {
          if (_localAudioTrack != null) {
            _localAudioTrack!.close();
            _localAudioTrack = null;
            debugPrint(' Audio track closed');
          }
        } catch (e) {
          _localAudioTrack = null;
          // debugPrint(' Error closing audio track: $e');
        }

        try {
          if (_localVideoTrack != null) {
            _localVideoTrack!.close();
            _localVideoTrack = null;
            // debugPrint(' Video track closed');
          }
        } catch (e) {
          _localVideoTrack = null;
          // debugPrint(' Error closing video track: $e');
        }

        _remoteVideoTracks.clear();

        // Leave channel
        try {
          if (_webClient != null) {
            await _webClient!.leave().toDart;
            _webClient = null;
          }
        } catch (e) {
          // debugPrint(' Error leaving channel: $e');
        }
      } else {
        if (_engine != null) {
          await _engine!.leaveChannel();
          await _engine!.release();
          _engine = null;
        }
      }

      // Call API to end call only if not skipped
      if (!skipApiCall && callId != null) {
        try {
          await ref.read(agoraRemoteRepoProvider).endCall(callId: callId);
        } catch (e) {
          // debugPrint(' Error calling endCall API: $e');
        }
      } else if (skipApiCall) {
        // debugPrint('⏭Skipped end call API (remote user ended)');
      }
    } catch (e) {
      // debugPrint(' Error ending call: $e');
    } finally {
      _isDisposed = true;
      _activeCallId = null;
      _endingCall = false;
      _currentCallType = 'audio';
      state = AgoraState(error: failure);
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _tokenRefreshTimer?.cancel();
    _callDurationTimer?.cancel();

    if (_isWeb) {
      _localAudioTrack = null;
      _localVideoTrack = null;
      _remoteVideoTracks.clear();
      _webClient = null;
    } else {
      try {
        if (_engine != null) {
          _engine!.leaveChannel();
          _engine!.release();
        }
      } catch (e) {
        // debugPrint('Error in dispose: $e');
      }
    }
    super.dispose();
  }
}
