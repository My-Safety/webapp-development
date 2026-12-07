import 'dart:ui_web' show BrowserPlatformLocation;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:mysafety_design_system/design_system/theme/_theme.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/src/features/smartcard/presentation/widgets/profile_card.dart';
import 'package:mysafety_web/src/features/smartcard/presentation/widgets/social_link_item.dart';
import 'package:mysafety_web/src/features/smartcard/domain/services/social_link_launcher.dart';
import 'package:mysafety_web/util/assets/assets.dart';
import 'package:share_plus/share_plus.dart';

class SmartCardScreen extends ConsumerStatefulWidget {
  final String? qrId;
  const SmartCardScreen({super.key, this.qrId});

  @override
  ConsumerState<SmartCardScreen> createState() => _SmartCardScreenState();
}

class _SmartCardScreenState extends ConsumerState<SmartCardScreen> {
  static const _browserLocation = BrowserPlatformLocation();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadSmartcardData();
    });
  }

  Future<void> _loadSmartcardData() async {
    final provider = ref.read(profileProvider.notifier);
    final qrId = widget.qrId ?? _getQrIdFromUrl();

    if (qrId.isNotEmpty) {
      provider.setQrId = qrId;

      await provider.resolveQr(qrId: qrId);
    }
  }

  String _getQrIdFromUrl() {
    return Uri.base.queryParameters['qrId'] ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final isLoading = profile.isHandleDoorBellLoading;
    final smartcard = profile.resolveQrResponse?.smartcard;
    final siteUrl = smartcard?.siteUrl?.trim() ?? '';
    final businessName = smartcard?.businessName?.trim() ?? '';
    final displayName = smartcard?.displayName?.trim() ?? '';
    final activeSocialLinks =
        smartcard?.activeSocialLinks
            ?.where((link) => link.isActive == true)
            .toList() ??
        [];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF151515), AppColors.primary],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('Business Details'),
          centerTitle: true,
          leading: IconButton(
            tooltip: 'Back',
            icon: SvgPicture.asset(Assets.landingBack, width: 32, height: 32),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                _browserLocation.go(-1);
              }
            },
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.share, color: Colors.white),
              onPressed: smartcard == null ? null : _shareProfile,
            ),
          ],
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : smartcard == null
            ? const Center(child: Text('Smart Card details are unavailable.'))
            : SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 375),
                    child: Column(
                      children: [
                        const SizedBox(height: 16),
                        _buildLogo(),
                        ProfileCard(
                          displayName: businessName.isNotEmpty
                              ? businessName
                              : displayName.isNotEmpty
                              ? displayName
                              : 'Smart Card',
                          bio: smartcard.bio ?? '',
                          avatarUrl:
                              profile.resolveQrResponse?.qr?.ownerId?.avatarUrl
                                  ?.toString() ??
                              '',
                        ),
                        if (siteUrl.isNotEmpty)
                          TextButton(
                            onPressed: () => SocialLinkLauncher.launch(
                              context,
                              'website',
                              siteUrl,
                            ),
                            child: Text(
                              smartcard.siteName?.trim().isNotEmpty == true
                                  ? smartcard.siteName!
                                  : 'Website',
                            ),
                          ),
                        const SizedBox(height: 24),
                        if (activeSocialLinks.isNotEmpty)
                          _buildSocialLinks(activeSocialLinks),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildLogo() {
    return Image.asset(Assets.logoprimery, height: 200, fit: BoxFit.contain);
  }

  Widget _buildSocialLinks(List activeSocialLinks) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 24,
        runSpacing: 20,
        alignment: WrapAlignment.center,
        children: activeSocialLinks
            .map((link) => SocialLinkItem(socialLink: link))
            .toList(),
      ),
    );
  }

  void _shareProfile() {
    final qrId = widget.qrId ?? _getQrIdFromUrl();
    final shareUrl = Uri.base
        .resolve(_browserLocation.getBaseHref() ?? '/')
        .replace(queryParameters: {'qrId': qrId});
    SharePlus.instance.share(ShareParams(text: shareUrl.toString()));
  }
}
