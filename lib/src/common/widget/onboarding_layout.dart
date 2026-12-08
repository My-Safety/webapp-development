import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mysafety_design_system/design_system/design_system.dart';
import 'package:mysafety_web/util/assets/assets.dart';

class OnboardingLayout extends StatelessWidget {
  const OnboardingLayout({
    super.key,
    required this.child,
    this.title,
    this.onBack,
    this.footer,
    this.horizontalPadding = 16,
  });

  static const background = Color(0xFF02071B);
  static const fieldColor = Color(0xFF0A1434);
  static const borderColor = Color(0xFF283450);
  static const muted = Color(0xFFAEB6C9);

  final Widget child;
  final String? title;
  final VoidCallback? onBack;
  final Widget? footer;
  final double horizontalPadding;

  static const headingStyle = TextStyle(
    color: Colors.white,
    fontFamily: BrandFontFamily.salmond,
    package: BrandConstansts.packageName,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 375),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: OnboardingDots()),
              SafeArea(
                child: DefaultTextStyle.merge(
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: BrandFontFamily.inter,
                    package: BrandConstansts.packageName,
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (title case final heading?) ...[
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              if (onBack != null) ...[
                                IconButton(
                                  tooltip: MaterialLocalizations.of(
                                    context,
                                  ).backButtonTooltip,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 40,
                                    height: 40,
                                  ),
                                  onPressed: onBack,
                                  icon: SvgPicture.asset(
                                    Assets.landingBack,
                                    width: 32,
                                    height: 32,
                                  ),
                                ),
                                const SizedBox(width: 24),
                              ],
                              Expanded(
                                child: Text(
                                  heading,
                                  style: headingStyle.copyWith(fontSize: 20),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                        ],
                        Expanded(child: SingleChildScrollView(child: child)),
                        if (footer case final action?)
                          Padding(
                            padding: const EdgeInsets.only(top: 12, bottom: 24),
                            child: action,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingButton extends StatelessWidget {
  const OnboardingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 46),
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.black,
        disabledBackgroundColor: AppColors.secondary.withAlpha(105),
        disabledForegroundColor: Colors.black,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(
          package: BrandConstansts.packageName,
          fontFamily: BrandFontFamily.inter,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: loading
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    color: Colors.black,
                    strokeWidth: 2,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(label)),
              ],
            )
          : Text(label),
    ),
  );
}

class OnboardingDots extends CustomPainter {
  const OnboardingDots();

  static const _dots = [
    Offset(.15, .145),
    Offset(.32, .085),
    Offset(.50, .155),
    Offset(.69, .135),
    Offset(.88, .29),
    Offset(.17, .25),
    Offset(.61, .37),
    Offset(.44, .42),
    Offset(.56, .49),
    Offset(.94, .60),
    Offset(.87, .63),
    Offset(.99, .69),
    Offset(.25, .90),
    Offset(.60, .87),
    Offset(.94, .87),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF20273D);
    for (final dot in _dots) {
      canvas.drawCircle(
        Offset(size.width * dot.dx, size.height * dot.dy),
        4,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant OnboardingDots oldDelegate) => false;
}
