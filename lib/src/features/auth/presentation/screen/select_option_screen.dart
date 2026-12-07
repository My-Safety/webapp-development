import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mysafety_design_system/design_system/design_system.dart'
    show BrandConstansts, BrandFontFamily;
import 'package:mysafety_web/core/model/profile/predefined_message/predefined_message_model.dart';
import 'package:mysafety_web/core/model/profile/state/profile_state.dart';
import 'package:mysafety_web/route/route_name.dart';
import 'package:mysafety_web/core/network/socket/web_socket.dart';
import 'package:mysafety_web/src/features/chat/presentation/provider/chat_provider.dart';
import 'package:mysafety_web/src/features/profile/presentation/provider/profile_provider.dart';
import 'package:mysafety_web/util/assets/assets.dart';

class SelectOptionScreen extends ConsumerStatefulWidget {
  final String? roomId;
  final String? qrId;
  final String? visitorId;
  const SelectOptionScreen({super.key, this.roomId, this.qrId, this.visitorId});

  @override
  ConsumerState<SelectOptionScreen> createState() => _SelectOptionScreenState();
}

class _SelectOptionScreenState extends ConsumerState<SelectOptionScreen> {
  static const _background = Color(0xFF02071B);
  static const _card = Color(0xFF112046);
  static const _border = Color(0xFF20366B);
  static const _accent = Color(0xFFFACC15);

  late ProfileNotifierProvider profileprovider;
  StreamSubscription? _callStartedSub;
  bool _hasInitialized = false;
  String _selectedLocation = 'With me';
  bool _quickMessagesLoaded = false;
  bool _openingChat = false;
  Future<void>? _chatConnection;

  String? get _roomId =>
      widget.roomId ?? profileprovider.qrScanResponse?.chatRoom?.id;

  void _selectLocation(String location) {
    if (_openingChat) return;
    setState(() => _selectedLocation = location);
    final matchingMessage = _quickMessagesLoaded
        ? profileprovider.predefinedMessages
              .where(
                (option) =>
                    option.title?.trim().toLowerCase() ==
                        location.toLowerCase() &&
                    (option.message?.trim().isNotEmpty ?? false),
              )
              .firstOrNull
        : null;
    _goToChat(
      matchingMessage ??
          PredefinedMessageModel(title: location, message: location),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_hasInitialized) {
        _hasInitialized = true;
        _resolveQrData(null);
        _chatConnection = _initializeChatConnection();
      }
    });
  }

  /// Resolve QR data to get profile information
  Future<void> _resolveQrData(LatLng? location) async {
    final qrId = widget.qrId ?? profileprovider.qrId;
    if (qrId != null) {
      await profileprovider.resolveQr(qrId: qrId, location: location);

      debugPrint(
        '🔍 Active Profile Type: ${profileprovider.activeProfileType}',
      );

      if (mounted &&
          const {
            'doorbell',
            'vehicle',
            'lostfound',
          }.contains(profileprovider.activeProfileType)) {
        await profileprovider.getPredefinedMessages(qrId: qrId);
        if (mounted) setState(() => _quickMessagesLoaded = true);
      }
    }
  }

  /// Initialize chat connection
  Future<void> _initializeChatConnection() async {
    final roomId = _roomId;

    if (roomId != null) {
      try {
        await ref.read(oneToOneChatControllerProvider.notifier).connect(roomId);
        if (mounted) _listenForCallStarted();
      } catch (error) {
        debugPrint('Landing chat connection failed: $error');
      }
    } else {
      debugPrint('⚠️ No room ID available for connection');
    }
  }

  /// Listen for call started events
  void _listenForCallStarted() {
    _callStartedSub = WebSocketService.callStartedStream.listen((data) {
      debugPrint('🎯 Call started payload: $data');
    });
  }

  /// Navigate to audio call
  void _goToAudioCall() {
    final qrId = widget.qrId;
    final roomId = widget.roomId;
    final visitorId = widget.visitorId ?? profileprovider.visitorId;
    if (roomId != null) {
      context.push(
        '${RouteName.agoraAudioCall}?qrId=$qrId&roomId=$roomId&visitorId=$visitorId',
      );
    } else {
      context.push(
        '${RouteName.agoraAudioCall}?qrId=$qrId&visitorId=$visitorId',
      );
    }
  }

  /// Navigate to video call
  void _goToVideoCall() {
    debugPrint('🎥 VIDEO CALL BUTTON CLICKED');
    final qrId = widget.qrId;
    final roomId = widget.roomId;
    final visitorId = widget.visitorId ?? profileprovider.visitorId;
    debugPrint('🎥 Navigating to: ${RouteName.agoraVideoCall}');
    debugPrint('🎥 qrId: $qrId, roomId: $roomId, visitorId: $visitorId');
    if (roomId != null) {
      context.push(
        '${RouteName.agoraVideoCall}?qrId=$qrId&roomId=$roomId&visitorId=$visitorId',
      );
    } else {
      context.push(
        '${RouteName.agoraVideoCall}?qrId=$qrId&visitorId=$visitorId',
      );
    }
  }

  Future<void> _goToChat([PredefinedMessageModel? quickMessage]) async {
    if (_openingChat) return;
    final roomId = _roomId;
    if (quickMessage != null && (roomId == null || roomId.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chat is unavailable for this scan.')),
      );
      return;
    }
    final qrId = widget.qrId ?? profileprovider.qrId;
    final visitorId = widget.visitorId ?? profileprovider.visitorId;
    final visitorName =
        profileprovider.resolveQrResponse?.qr?.ownerId?.name ?? 'OWNER';
    final profileType = profileprovider.activeProfileType;

    final route = Uri(
      path: RouteName.oneToOneChatScreen,
      queryParameters: {
        'roomId': ?roomId,
        'qrId': ?qrId,
        'visitorName': visitorName,
        'profileType': ?profileType,
        'visitorId': ?visitorId,
      },
    );
    _openingChat = true;
    try {
      await _chatConnection;
      if (!mounted) return;
      await context.push<void>(route.toString(), extra: quickMessage);
    } finally {
      _openingChat = false;
    }
  }

  @override
  void dispose() {
    _callStartedSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    profileprovider = ref.read(profileProvider.notifier);
    final state = ref.watch(profileProvider);
    final presentation = _LandingPresentation.fromState(state);

    return Scaffold(
      backgroundColor: _background,
      body: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: _DotPainter())),
          SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 375),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 19, 12, 0),
                  child: Column(
                    children: [
                      _LandingHeader(
                        title: presentation.title,
                        onBack: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/');
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      Expanded(
                        child: state.isHandleDoorBellLoading
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: _accent,
                                ),
                              )
                            : SingleChildScrollView(
                                child: _LandingContent(
                                  presentation: presentation,
                                  selectedLocation: _selectedLocation,
                                  onLocationSelected: _selectLocation,
                                  onMessage: _goToChat,
                                  quickMessages: _quickMessagesLoaded
                                      ? state.predefinedMessages
                                            .where(
                                              (option) =>
                                                  option.message
                                                      ?.trim()
                                                      .isNotEmpty ??
                                                  false,
                                            )
                                            .where(
                                              (option) =>
                                                  !presentation
                                                      .showLocationOptions ||
                                                  !_LocationChoices.matches(
                                                    option.title,
                                                  ),
                                            )
                                            .toList()
                                      : const [],
                                  onQuickMessage: _goToChat,
                                  onVoiceCall: _goToAudioCall,
                                  onVideoCall: _goToVideoCall,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 41,
      child: Row(
        children: [
          const SizedBox(width: 3),
          Semantics(
            button: true,
            label: 'Back',
            child: InkWell(
              onTap: onBack,
              customBorder: const CircleBorder(),
              child: SvgPicture.asset(
                Assets.landingBack,
                width: 32,
                height: 32,
              ),
            ),
          ),
          const SizedBox(width: 29),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: BrandFontFamily.salmond,
                package: BrandConstansts.packageName,
                fontSize: 20,
                height: 2.05,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.24,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LandingContent extends StatelessWidget {
  const _LandingContent({
    required this.presentation,
    required this.selectedLocation,
    required this.onLocationSelected,
    required this.onMessage,
    required this.quickMessages,
    required this.onQuickMessage,
    required this.onVoiceCall,
    required this.onVideoCall,
  });

  final _LandingPresentation presentation;
  final String selectedLocation;
  final ValueChanged<String> onLocationSelected;
  final VoidCallback onMessage;
  final List<PredefinedMessageModel> quickMessages;
  final ValueChanged<PredefinedMessageModel> onQuickMessage;
  final VoidCallback onVoiceCall;
  final VoidCallback onVideoCall;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      style: const TextStyle(
        package: BrandConstansts.packageName,
        fontFamily: BrandFontFamily.inter,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          _Hero(presentation: presentation),
          if (presentation.showLocationOptions) ...[
            const SizedBox(height: 24),
            const Text(
              'Where is it now?',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                height: 18 / 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 24),
            _LocationChoices(
              selected: selectedLocation,
              onSelected: onLocationSelected,
            ),
          ],
          if (quickMessages.isNotEmpty) ...[
            const SizedBox(height: 24),
            if (presentation.choicePrompt case final prompt?) ...[
              Text(
                prompt,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Text(
                'Tap an option to alert the owner.',
                style: TextStyle(color: Color(0xFF9BB0D4), fontSize: 14),
              ),
              const SizedBox(height: 16),
            ],
            for (final option in quickMessages)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _SelectOptionScreenState._card,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    side: const BorderSide(
                      color: _SelectOptionScreenState._border,
                    ),
                  ),
                  onPressed: () => onQuickMessage(option),
                  child: Text(
                    option.title?.trim().isNotEmpty == true
                        ? option.title!
                        : option.message!,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ] else
            SizedBox(height: presentation.showLocationOptions ? 108 : 24),
          _ActionButton(
            label: 'Send a message',
            asset: Assets.landingMessage,
            primary: true,
            onTap: onMessage,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: 'Voice Call',
                  asset: Assets.landingCall,
                  onTap: onVoiceCall,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionButton(
                  label: 'Video call',
                  asset: Assets.landingVideo,
                  iconSize: 20,
                  onTap: onVideoCall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            "The owner's number stays private. On video, the owner's face is masked.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF9BB0D4),
              fontSize: 13,
              height: 18 / 13,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 24),
          const Center(child: _LandingLogo()),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.presentation});

  final _LandingPresentation presentation;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 152),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFF192C5B),
              shape: BoxShape.circle,
            ),
            child: Icon(
              presentation.icon,
              color: _SelectOptionScreenState._accent,
              size: 28,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            presentation.heading,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              height: 32 / 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Text(
              presentation.description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 20 / 14,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationChoices extends StatelessWidget {
  const _LocationChoices({required this.selected, required this.onSelected});

  static const _choices = [
    'With me',
    'With security',
    'At reception',
    'Left where I found it',
  ];

  static bool matches(String? title) => _choices.any(
    (choice) => choice.toLowerCase() == title?.trim().toLowerCase(),
  );

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 10,
        runSpacing: 14,
        children: _choices.map((choice) {
          final isSelected = choice == selected;
          return SizedBox(
            width: (constraints.maxWidth - 10) / 2,
            height: 48,
            child: Material(
              color: isSelected
                  ? _SelectOptionScreenState._accent
                  : _SelectOptionScreenState._card,
              shape: StadiumBorder(
                side: BorderSide(
                  color: isSelected
                      ? _SelectOptionScreenState._accent
                      : _SelectOptionScreenState._border,
                ),
              ),
              child: InkWell(
                onTap: () => onSelected(choice),
                customBorder: const StadiumBorder(),
                child: Center(
                  child: Text(
                    choice,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isSelected
                          ? const Color(0xFF081533)
                          : Colors.white,
                      fontSize: 14,
                      height: 18 / 14,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.asset,
    required this.onTap,
    this.primary = false,
    this.iconSize,
  });

  final String label;
  final String asset;
  final VoidCallback onTap;
  final bool primary;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: primary ? 47 : 48,
      child: Material(
        color: primary
            ? _SelectOptionScreenState._accent
            : _SelectOptionScreenState._card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(primary ? 18 : 12),
          side: const BorderSide(color: _SelectOptionScreenState._border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(primary ? 18 : 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                asset,
                width: iconSize ?? (primary ? 20 : 18),
                height: iconSize ?? (primary ? 20 : 18),
              ),
              SizedBox(width: primary ? 5 : 7),
              Text(
                label,
                style: TextStyle(
                  color: primary ? Colors.black : Colors.white,
                  fontSize: primary ? 16 : 15,
                  height: 20 / (primary ? 16 : 15),
                  fontWeight: primary ? FontWeight.w600 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LandingLogo extends StatelessWidget {
  const _LandingLogo();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: SizedBox(
        width: 82,
        height: 49,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              top: -20,
              child: Image.asset(
                Assets.landingLogo,
                width: 82,
                height: 82,
                fit: BoxFit.cover,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LandingPresentation {
  const _LandingPresentation({
    required this.title,
    required this.heading,
    required this.description,
    required this.icon,
    required this.showLocationOptions,
    this.choicePrompt,
  });

  final String title;
  final String heading;
  final String description;
  final IconData icon;
  final bool showLocationOptions;
  final String? choicePrompt;

  factory _LandingPresentation.fromState(ProfileState state) {
    switch (state.activeProfileType) {
      case 'doorbell':
        final home =
            state.resolveQrResponse?.doorbell?.houseName ?? 'this home';
        return _LandingPresentation(
          title: 'Doorbell Scan',
          heading: home,
          description: 'You scanned this doorbell',
          icon: Icons.notifications_none_rounded,
          showLocationOptions: false,
          choicePrompt: 'Who are you?',
        );
      case 'vehicle':
        final vehicle = state.resolveQrResponse?.vehicle;
        final label =
            vehicle?.vehicleNumber ?? vehicle?.vehicleType ?? 'a vehicle';
        return _LandingPresentation(
          title: 'Choose the problem',
          heading: label,
          description: "You scanned this vehicle's decal",
          icon: Icons.directions_car_outlined,
          showLocationOptions: false,
          choicePrompt: "What's the problem?",
        );
      case 'lostfound':
        final item = state.resolveQrResponse?.lostfound?.itemName ?? 'an item';
        return _LandingPresentation(
          title: 'Lost and found Scan',
          heading: 'Thanks for helping!',
          description: 'You found $item. The owner will be told right away.',
          icon: Icons.sell_outlined,
          showLocationOptions: true,
        );
      default:
        return const _LandingPresentation(
          title: 'MySafety Scan',
          heading: 'Thanks for helping!',
          description: 'The owner will be told right away.',
          icon: Icons.qr_code_rounded,
          showLocationOptions: false,
        );
    }
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter();

  static const _dots = <Offset>[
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
