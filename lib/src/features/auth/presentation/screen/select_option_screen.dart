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
  String? _selectedQuickMessage;
  bool _quickMessagesLoaded = false;
  bool _openingChat = false;
  Future<void>? _chatConnection;

  String? get _roomId =>
      widget.roomId ?? profileprovider.qrScanResponse?.chatRoom?.id;
  String? get _qrId => widget.qrId ?? profileprovider.qrId;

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

  void _openScanAction(String path, {bool isCall = false}) {
    final qrId = _qrId;
    if (qrId == null || qrId.isEmpty || qrId == 'null') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please scan the QR code again.')),
      );
      return;
    }
    final route = Uri(
      path: path,
      queryParameters: {
        'qrId': qrId,
        if (isCall) ...{
          'roomId': ?_roomId,
          'visitorId': ?(widget.visitorId ?? profileprovider.visitorId),
        },
      },
    );
    context.push(route.toString());
  }

  void _selectQuickMessage(PredefinedMessageModel message) {
    if (_openingChat) return;
    setState(() => _selectedQuickMessage = message.title);
    _goToChat(message);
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
    final quickMessages = presentation.options(
      _quickMessagesLoaded ? state.predefinedMessages : const [],
    );

    return Scaffold(
      backgroundColor: _background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 375),
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _DotPainter())),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    presentation.isVehicle ? 14 : 13,
                    presentation.isVehicle ? 10 : 19,
                    presentation.isVehicle ? 11 : 12,
                    0,
                  ),
                  child: Column(
                    children: [
                      _LandingHeader(
                        title: presentation.title,
                        inset: presentation.isVehicle ? 0 : 3,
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
                            : _LandingContent(
                                presentation: presentation,
                                selectedLocation: _selectedLocation,
                                selectedQuickMessage: _selectedQuickMessage,
                                onLocationSelected: _selectLocation,
                                onMessage: _goToChat,
                                quickMessages: quickMessages,
                                onQuickMessage: _selectQuickMessage,
                                onVoiceCall: () => _openScanAction(
                                  RouteName.agoraAudioCall,
                                  isCall: true,
                                ),
                                onVideoCall: () => _openScanAction(
                                  RouteName.agoraVideoCall,
                                  isCall: true,
                                ),
                                onReport: () =>
                                    _openScanAction(RouteName.reportAccedent),
                              ),
                      ),
                    ],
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

class _LandingHeader extends StatelessWidget {
  const _LandingHeader({
    required this.title,
    required this.inset,
    required this.onBack,
  });

  final String title;
  final double inset;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 41,
      child: Row(
        children: [
          SizedBox(width: inset),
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
    required this.selectedQuickMessage,
    required this.onLocationSelected,
    required this.onMessage,
    required this.quickMessages,
    required this.onQuickMessage,
    required this.onVoiceCall,
    required this.onVideoCall,
    required this.onReport,
  });

  final _LandingPresentation presentation;
  final String selectedLocation;
  final String? selectedQuickMessage;
  final ValueChanged<String> onLocationSelected;
  final VoidCallback onMessage;
  final List<PredefinedMessageModel> quickMessages;
  final ValueChanged<PredefinedMessageModel> onQuickMessage;
  final VoidCallback onVoiceCall;
  final VoidCallback onVideoCall;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final isVehicle = presentation.isVehicle;
    final hasSummary = presentation.choicePrompt != null;
    final messageButton = _ActionButton(
      label: 'Send a message',
      asset: Assets.landingMessage,
      primary: true,
      onTap: onMessage,
    );

    return DefaultTextStyle.merge(
      style: const TextStyle(
        package: BrandConstansts.packageName,
        fontFamily: BrandFontFamily.inter,
      ),
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: viewport.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasSummary)
                    _ScanSummary(presentation: presentation)
                  else ...[
                    const SizedBox(height: 8),
                    _Hero(presentation: presentation),
                  ],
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
                    SizedBox(height: hasSummary ? (isVehicle ? 20 : 28) : 20),
                    if (presentation.choicePrompt case final prompt?) ...[
                      Text(
                        prompt,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          height: 22 / 16,
                          fontWeight: isVehicle
                              ? FontWeight.w600
                              : FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isVehicle
                            ? 'Tap one. The owner is alerted right away.'
                            : 'Tap one. The owner is notified right away.',
                        style: const TextStyle(
                          color: Color(0xFF9BB0D4),
                          fontSize: 14,
                          height: 20 / 14,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _OptionGrid(
                      children: [
                        for (final option in quickMessages)
                          _ChoiceButton(
                            label: option.title!,
                            selected:
                                !isVehicle &&
                                hasSummary &&
                                option.title ==
                                    (selectedQuickMessage ??
                                        quickMessages.first.title),
                            onTap: () => onQuickMessage(option),
                          ),
                      ],
                    ),
                  ],
                  if (isVehicle) ...[const SizedBox(height: 12), messageButton],
                  const SizedBox(height: 16),
                  const Spacer(),
                  if (isVehicle)
                    _ActionButton(
                      label: 'Report Accident',
                      icon: Icons.warning_amber_rounded,
                      danger: true,
                      onTap: onReport,
                    )
                  else
                    messageButton,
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
                  _PrivacyNote(isVehicle: isVehicle),
                  SizedBox(height: isVehicle ? 8 : 24),
                  const Center(child: _LandingLogo()),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanSummary extends StatelessWidget {
  const _ScanSummary({required this.presentation});

  final _LandingPresentation presentation;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(minHeight: presentation.isVehicle ? 65 : 59),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: _SelectOptionScreenState._card,
        border: Border.all(color: _SelectOptionScreenState._border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFF192C5B),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              presentation.icon,
              color: _SelectOptionScreenState._accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  presentation.heading,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  presentation.description,
                  style: TextStyle(
                    color: const Color(0xFFB5BDD0),
                    fontSize: presentation.isVehicle ? 12 : 14,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote({required this.isVehicle});

  final bool isVehicle;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFF9BB0D4);
    const style = TextStyle(color: color, fontSize: 13, height: 18 / 13);
    if (!isVehicle) {
      return const Text(
        "The owner's number stays private. On video, the owner's face is masked.",
        textAlign: TextAlign.center,
        style: style,
      );
    }
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.shield_outlined, color: color, size: 14),
        SizedBox(width: 6),
        Flexible(
          child: Text('Your number is never shown to the owner.', style: style),
        ),
      ],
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
  Widget build(BuildContext context) => _OptionGrid(
    gap: 10,
    children: [
      for (final choice in _choices)
        _ChoiceButton(
          label: choice,
          selected: choice == selected,
          pill: true,
          onTap: () => onSelected(choice),
        ),
    ],
  );
}

class _OptionGrid extends StatelessWidget {
  const _OptionGrid({required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var index = 0; index < children.length; index += 2) ...[
        if (index > 0) const SizedBox(height: 14),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[index]),
              SizedBox(width: gap),
              Expanded(
                child: index + 1 < children.length
                    ? children[index + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ],
    ],
  );
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.pill = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(pill ? 99 : 12),
      side: BorderSide(
        color: selected
            ? _SelectOptionScreenState._accent
            : _SelectOptionScreenState._border,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? (pill
                  ? _SelectOptionScreenState._accent
                  : const Color(0xFF292515))
            : _SelectOptionScreenState._card,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: pill ? Alignment.center : Alignment.centerLeft,
            padding: EdgeInsets.symmetric(
              horizontal: pill ? 6 : 16,
              vertical: 3,
            ),
            child: Text(
              label,
              textAlign: pill ? TextAlign.center : TextAlign.start,
              style: TextStyle(
                color: pill && selected
                    ? const Color(0xFF081533)
                    : Colors.white,
                fontSize: pill ? 14 : 15,
                height: 1.25,
                fontWeight: pill && selected
                    ? FontWeight.w600
                    : FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    this.asset,
    this.icon,
    required this.onTap,
    this.primary = false,
    this.iconSize,
    this.danger = false,
  });

  final String label;
  final String? asset;
  final IconData? icon;
  final VoidCallback onTap;
  final bool primary;
  final double? iconSize;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(primary ? 18 : (danger ? 14 : 12));
    const dangerColor = Color(0xFFD8233C);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: primary ? 47 : 48),
      child: Material(
        color: primary
            ? _SelectOptionScreenState._accent
            : (danger ? dangerColor : _SelectOptionScreenState._card),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: danger ? dangerColor : _SelectOptionScreenState._border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (asset case final path?)
                  SvgPicture.asset(
                    path,
                    width: iconSize ?? (primary ? 20 : 18),
                    height: iconSize ?? (primary ? 20 : 18),
                  )
                else
                  Icon(icon, color: Colors.white, size: 22),
                SizedBox(width: primary ? 5 : (danger ? 12 : 7)),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: primary ? Colors.black : Colors.white,
                      fontSize: primary ? 16 : 15,
                      height: 20 / (primary ? 16 : 15),
                      fontWeight: primary ? FontWeight.w600 : FontWeight.w700,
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
    this.isVehicle = false,
    this.optionLabels = const {},
  });

  final String title;
  final String heading;
  final String description;
  final IconData icon;
  final bool showLocationOptions;
  final String? choicePrompt;
  final bool isVehicle;
  final Map<String, List<String>> optionLabels;

  List<PredefinedMessageModel> options(List<PredefinedMessageModel> messages) {
    final available = messages
        .where((option) => option.message?.trim().isNotEmpty ?? false)
        .toList();
    final result = <PredefinedMessageModel>[];

    // Keep the API's message and audio code for matching choices.
    for (final entry in optionLabels.entries) {
      final labels = [entry.key, ...entry.value].map(_normalize).toSet();
      final index = available.indexWhere(
        (option) => labels.contains(_normalize(option.title ?? '')),
      );
      result.add(
        index < 0
            ? PredefinedMessageModel(title: entry.key, message: entry.key)
            : available.removeAt(index).copyWith(title: entry.key),
      );
    }

    for (final option in available) {
      final title = option.title?.trim();
      if (showLocationOptions && _LocationChoices.matches(title)) continue;
      result.add(
        option.copyWith(
          title: title?.isNotEmpty == true ? title : option.message,
        ),
      );
    }
    return result;
  }

  static String _normalize(String label) =>
      label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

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
          optionLabels: const {
            'Delivery': ['Delivery person', 'I am here for delivery'],
            'Guest': ['Visitor'],
            'Newspaper or milk': [
              'Newspaper / Milk',
              'Newspaper/Milk delivery',
            ],
            'Service visit': ['Service', 'Service provider'],
            'Neighbour': ['Neighbor'],
          },
        );
      case 'vehicle':
        final vehicle = state.resolveQrResponse?.vehicle;
        final details = [
          vehicle?.color?.trim(),
          vehicle?.vehicleType?.trim(),
        ].whereType<String>().where((value) => value.isNotEmpty).join(' ');
        final number = vehicle?.vehicleNumber?.trim().toUpperCase() ?? '';
        final registration = RegExp(
          r'^([A-Z]{2})\s*(\d{2}).*(\d{4})$',
        ).firstMatch(number);
        final plate = registration == null
            ? number
            : '${registration[1]} ${registration[2]} •• ${registration[3]}';
        final label = [
          details,
          plate,
        ].where((value) => value.isNotEmpty).join(' · ');
        return _LandingPresentation(
          title: 'Choose the problem',
          heading: label.isEmpty ? 'Vehicle' : label,
          description: "You scanned this vehicle's decal",
          icon: Icons.directions_car_outlined,
          showLocationOptions: false,
          choicePrompt: "What's the problem?",
          isVehicle: true,
          optionLabels: const {
            'Blocking my way': ['Improper parking', 'Blocking the way'],
            'Window or door open': [
              'Car windows open',
              'Window open',
              'Door open',
            ],
            'Lights left on': ['Lights left switched on', 'Lights on'],
            'Flat tyre': ['Flat tire', 'Flat tires', 'Flat tyres'],
            'Child or pet inside': ['Children or pets locked in vehicle'],
            'Damage to vehicle': [
              'Any kind of damage to the vehicle',
              'Vehicle damage',
            ],
          },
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
