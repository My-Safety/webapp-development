import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mysafety_web/core/model/base/base_dynamic_response_model.dart';
import 'package:mysafety_web/core/model/vehicle/state/vehicle_state.dart';
import 'package:mysafety_web/src/features/vehicle/data/vehicle_remote_repo.dart';
import 'package:mysafety_web/src/features/vehicle/data/vehicle_repo.dart';
import 'package:mysafety_web/src/features/vehicle/presentation/provider/vehicle_provider.dart';

class _PendingVehicleRepo implements VehicleRepo {
  final maskedCallCompleter = Completer<BaseDynamicResponse<dynamic>>();
  int maskedCallCount = 0;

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
  }) {
    maskedCallCount++;
    return maskedCallCompleter.future;
  }
}

void main() {
  test(
    'provider owns masked-call loading and backend feedback state',
    () async {
      final repository = _PendingVehicleRepo();
      final container = ProviderContainer(
        overrides: [vehicleRemoteRepoProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(vehicleProvider.notifier);
      final firstCall = notifier.initiateMaskedCall(
        qrId: 'vehicle-qr-id',
        phone2: '7674062780',
        contactKey: 'contact-1',
      );

      expect(
        container.read(vehicleProvider).maskedCallStatus,
        VehicleMaskedCallStatus.loading,
      );
      expect(container.read(vehicleProvider).maskedCallContactKey, 'contact-1');

      final duplicateCall = notifier.initiateMaskedCall(
        qrId: 'vehicle-qr-id',
        phone2: '7674062780',
        contactKey: 'contact-1',
      );
      expect(repository.maskedCallCount, 1);

      repository.maskedCallCompleter.complete(
        BaseDynamicResponse<dynamic>.success(
          message: 'Backend masked-call message',
        ),
      );
      await Future.wait([firstCall, duplicateCall]);

      final state = container.read(vehicleProvider);
      expect(state.maskedCallStatus, VehicleMaskedCallStatus.success);
      expect(state.maskedCallContactKey, isNull);
      expect(state.maskedCallMessage, 'Backend masked-call message');
    },
  );
}
