import 'package:freezed_annotation/freezed_annotation.dart';

part 'vehicle_state.freezed.dart';

enum VehicleMaskedCallStatus { idle, loading, success, failure }

@freezed
class VehicleState with _$VehicleState {
  const factory VehicleState({
    @Default(VehicleMaskedCallStatus.idle)
    VehicleMaskedCallStatus maskedCallStatus,
    String? maskedCallContactKey,
    String? maskedCallMessage,
  }) = _VehicleState;
}
