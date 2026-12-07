import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/core/model/vehicle/state/vehicle_state.dart';
import 'package:mysafety_web/route/navigation_service.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/src/features/vehicle/presentation/provider/vehicle_provider.dart';
import 'package:mysafety_web/src/features/vehicle/presentation/widgets/insurence_card.dart';
import 'package:mysafety_web/src/features/vehicle/presentation/widgets/sos_item_widget.dart';
import 'package:mysafety_web/util/assets/assets.dart';

class ReportAccedentScreen extends ConsumerWidget {
  final String? qrId;
  const ReportAccedentScreen({super.key, this.qrId});

  Future<void> _makeSosCall(WidgetRef ref, String phoneNumber) async {
    await ref.read(vehicleProvider.notifier).makePhoneCall(phoneNumber);
  }

  Future<void> _handleEmergencyCall(
    WidgetRef ref,
    String contactKey,
    String? phoneNumber,
  ) async {
    if (ref.read(vehicleProvider).maskedCallStatus ==
        VehicleMaskedCallStatus.loading) {
      return;
    }

    final profile = ref.read(profileProvider);
    final resolvedQrId = qrId ?? profile.qrId;
    final phone2 = phoneNumber?.trim() ?? '';

    if (resolvedQrId == null || resolvedQrId.isEmpty) {
      NavigationService.showErrorSnackbar(
        message: 'Unable to identify this vehicle QR.',
      );
      return;
    }

    if (phone2.isEmpty) {
      NavigationService.showErrorSnackbar(
        message: 'Emergency contact number is unavailable.',
      );
      return;
    }

    await ref
        .read(vehicleProvider.notifier)
        .initiateMaskedCall(
          qrId: resolvedQrId,
          phone2: phone2,
          contactKey: contactKey,
        );
  }

  String _maskedMobile(String? value) {
    final digits = value?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digits.isEmpty) return 'Number unavailable';

    final localNumber = digits.length > 10
        ? digits.substring(digits.length - 10)
        : digits;
    final visibleCount = localNumber.length >= 6 ? 6 : 0;
    final maskCount = localNumber.length - visibleCount;
    final maskedPart = List.filled(maskCount, '*').join();
    final visiblePart = localNumber.substring(maskCount);
    final countryCode = localNumber.length == 10 ? '+91-' : '';

    return '$countryCode$maskedPart$visiblePart';
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: BrandText.white(data: title, fontWeight: FontWeight.w600),
    );
  }

  Widget _emptyContacts() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: BrandRoundedContainer(
        borderColor: AppColors.white.withAlpha(38),
        borderRadius: 8,
        color: AppColors.darkBlue,
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              Image(image: AssetImage(Assets.user), width: 28, height: 28),
              SizedBox(width: 12),
              Expanded(
                child: BrandText.white(data: 'No emergency contacts available'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicleState = ref.watch(vehicleProvider);
    final provider = ref.read(vehicleProvider.notifier);
    final profile = ref.watch(profileProvider);
    final vehicle = profile.resolveQrResponse?.vehicle;
    final emergencyContacts = vehicle?.emergencyContacts ?? const [];

    ref.listen<VehicleState>(vehicleProvider, (previous, next) {
      if (previous?.maskedCallStatus == next.maskedCallStatus) return;

      final message = next.maskedCallMessage?.trim();
      if (message == null || message.isEmpty) return;

      if (next.maskedCallStatus == VehicleMaskedCallStatus.success) {
        NavigationService.showSuccessSnackbar(message: message);
      } else if (next.maskedCallStatus == VehicleMaskedCallStatus.failure) {
        NavigationService.showErrorSnackbar(message: message);
      }
    });

    return BaseLayout(
      showBgImage: false,
      appBar: const BrandAppBar(title: 'Report Accident'),
      floatingActionButton: BrandIconButton.next(
        width: 58,
        height: 58,
        onTap: () => Navigator.of(context).maybePop(),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      child: Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 96),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InsurenceCard(
                title: 'Policies',
                insuranceName: vehicle?.insurance?.companyName ?? '',
                policyNumber: vehicle?.insurance?.policyNo ?? '',
              ),
              _sectionTitle('Contacts'),
              if (emergencyContacts.isEmpty)
                _emptyContacts()
              else
                ...emergencyContacts.asMap().entries.map((entry) {
                  final contact = entry.value;
                  final contactKey = contact.id ?? entry.key.toString();

                  return SosItemWidget(
                    key: ValueKey('emergency-contact-$contactKey'),
                    imageUrl: Assets.user,
                    imageSize: 28,
                    title: contact.name,
                    subTitle: _maskedMobile(contact.mobile),
                    isLoading:
                        vehicleState.maskedCallStatus ==
                            VehicleMaskedCallStatus.loading &&
                        vehicleState.maskedCallContactKey == contactKey,
                    onTap: () =>
                        _handleEmergencyCall(ref, contactKey, contact.mobile),
                  );
                }),
              _sectionTitle('Sos'),
              ListView.builder(
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: provider.sosList.length,
                itemBuilder: (context, index) {
                  final item = provider.sosList[index];
                  return SosItemWidget(
                    imageUrl: item.icon,
                    title: item.title,
                    onTap: item.number == null
                        ? null
                        : () => _makeSosCall(ref, item.number!),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
