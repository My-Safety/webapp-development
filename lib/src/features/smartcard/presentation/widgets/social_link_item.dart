import 'package:flutter/material.dart';
import 'package:mysafety_design_system/design_system/design_system.dart'
    show BrandConstansts, BrandFontFamily;
import 'package:mysafety_web/util/assets/assets.dart';
import '../../domain/models/social_link_view_model.dart';
import '../../domain/services/social_link_launcher.dart';
import '../../domain/services/social_link_style_helper.dart';
import 'social_link_icon.dart';

class SocialLinkItem extends StatelessWidget {
  final dynamic socialLink;

  const SocialLinkItem({super.key, required this.socialLink});

  @override
  Widget build(BuildContext context) {
    final viewModel = SocialLinkViewModel.fromDynamic(socialLink);

    if (!viewModel.isValid) return const SizedBox.shrink();

    void openLink() =>
        SocialLinkLauncher.launch(context, viewModel.platform, viewModel.value);

    if (viewModel.platform.trim().toLowerCase() == 'whatsapp') {
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(7),
        side: const BorderSide(color: Color(0xFF292D39)),
      );
      return Material(
        color: const Color(0xFF1F2130),
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: openLink,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 70, maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Image.asset(Assets.smartcardWhatsApp, width: 32, height: 32),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'WhatsApp Links',
                      style: TextStyle(
                        color: Color(0xFFA8AAB7),
                        fontSize: 18,
                        package: BrandConstansts.packageName,
                        fontFamily: BrandFontFamily.inter,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final backgroundColor = SocialLinkStyleHelper.getBackgroundColor(
      viewModel.platform,
    );
    final label = SocialLinkStyleHelper.getDisplayLabel(viewModel.platform);

    return GestureDetector(
      onTap: openLink,
      child: SizedBox(
        width: 68,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SocialLinkIcon(
              imageUrl: viewModel.imageUrl,
              backgroundColor: backgroundColor,
            ),
            const SizedBox(height: 7),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w400,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
