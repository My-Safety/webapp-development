import 'package:mysafety_web/core/model/base/base_dynamic_response_model.dart';

abstract class VehicleRepo {
  Future<BaseDynamicResponse<dynamic>> initiateAutoCall({
    required String qrId,
    String? audioCode,
  });

  Future<BaseDynamicResponse<dynamic>> initiateMaskedCall({
    required String qrId,
    required String phone2,
  });
}
