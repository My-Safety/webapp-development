// Copyright (c) 2025, Indo-Sakura Software Pvt Ltd. All rights reserved.
// Created By Adwaith c, 16/12/2025
// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'agora_start_call_response_model.freezed.dart';
part 'agora_start_call_response_model.g.dart';

@freezed
class AgoraStartCallResponseModel with _$AgoraStartCallResponseModel {
  const factory AgoraStartCallResponseModel({
    required String callId,
    required String channelName,
    required String endsAt,
    required int maxDurationSeconds,
    required int maxParticipants,
    @Default('audio') String callType,
  }) = _AgoraStartCallResponseModel;

  factory AgoraStartCallResponseModel.fromJson(Map<String, dynamic> json) {
    // Only the call ID is needed here. Channel credentials come from join,
    // and the backend may omit call limits when acknowledging the start.
    final callId = json['callId'];
    if (callId is! String || callId.trim().isEmpty) {
      throw const FormatException('Start-call response is missing a call ID.');
    }
    return _$AgoraStartCallResponseModelFromJson({
      ...json,
      'callId': callId.trim(),
      'channelName': _optionalString(json['channelName']),
      'endsAt': _optionalString(json['endsAt']),
      'maxDurationSeconds': _optionalInt(json['maxDurationSeconds']),
      'maxParticipants': _optionalInt(json['maxParticipants']),
      'callType': json['callType'] is String ? json['callType'] : 'audio',
    });
  }

  static String _optionalString(Object? value) => value is String ? value : '';

  static int _optionalInt(Object? value) => switch (value) {
    num number => number.toInt(),
    String number => int.tryParse(number) ?? 0,
    _ => 0,
  };
}
