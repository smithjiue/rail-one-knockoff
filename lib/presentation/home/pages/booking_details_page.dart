import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rail_one/core/di/injection.dart';
import 'package:rail_one/core/storage/local_storage_service.dart';
import 'package:rail_one/core/storage/models/stored_booking.dart';
import 'package:rail_one/core/theme/app_colors.dart';
import 'package:rail_one/core/utils/ticket_qr_crypto.dart';
import 'package:rail_one/presentation/home/widgets/animated_countdown.dart';
import 'package:screen_brightness/screen_brightness.dart';

class BookingDetailsPage extends StatefulWidget {
  const BookingDetailsPage({super.key, required this.booking});

  final StoredBooking booking;

  @override
  State<BookingDetailsPage> createState() => _BookingDetailsPageState();
}

class _BookingDetailsPageState extends State<BookingDetailsPage>
    with WidgetsBindingObserver {
  static const _previewAccent = Color.fromARGB(255, 167, 150, 252);
  static const _previewDuration = Duration(minutes: 5);
  static const _contentBg = Color(0xFFECECEC);
  static const _dateOrange = Color.fromARGB(255, 255, 150, 12);

  final _storage = sl<LocalStorageService>();
  Timer? _timer;
  Duration _previewRemaining = _previewDuration;

  String _userName = 'Guest User';
  String _mobile = '—';
  String _ageLabel = '—';
  bool _previewExpiredHandled = false;
  late String _qrCodeData;

  StoredBooking get _booking => widget.booking;

  String _buildQrPayload() => TicketQrCrypto.buildEncryptedPayload(
    booking: _booking,
    passengerName: _userName,
    passengerMobile: _mobile,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setMaxBrightness();
    _qrCodeData = _buildQrPayload();
    _loadUserInfo();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_previewRemaining.inSeconds <= 0) {
        _handlePreviewExpired();
        return;
      }
      setState(() => _previewRemaining -= const Duration(seconds: 1));
      if (_previewRemaining.inSeconds <= 0) {
        _handlePreviewExpired();
      }
    });
  }

  Future<void> _setMaxBrightness() async {
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(1.0);
    } catch (_) {}
  }

  Future<void> _resetBrightness() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _setMaxBrightness();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _resetBrightness();
    }
  }

  void _handlePreviewExpired() {
    if (_previewExpiredHandled) return;
    _previewExpiredHandled = true;
    _timer?.cancel();
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _resetBrightness();
    super.dispose();
  }

  Future<void> _loadUserInfo() async {
    final name = await _storage.getRegisteredName();
    final mobile = await _storage.getRegisteredMobile();
    final dob = await _storage.getRegisteredDateOfBirth();
    final profile = await _storage.getUserProfile();

    if (!mounted) return;
    setState(() {
      _userName = _firstNonEmpty(name, profile?.displayName) ?? 'Guest User';
      _mobile = _firstNonEmpty(mobile, profile?.mobile) ?? '—';
      _ageLabel = _ageLabelFrom(dob);
      _qrCodeData = _buildQrPayload();
    });
  }

  String _ageLabelFrom(DateTime? dob) {
    if (dob == null) return '—';
    final today = DateTime.now();
    var years = today.year - dob.year;
    final birthdayThisYear = DateTime(today.year, dob.month, dob.day);
    if (today.isBefore(birthdayThisYear)) years--;
    if (years < 0) return '—';
    return years == 1 ? '1 year' : '$years years';
  }

  String? _firstNonEmpty(String? a, String? b) {
    final first = a?.trim();
    if (first != null && first.isNotEmpty) return first;
    final second = b?.trim();
    if (second != null && second.isNotEmpty) return second;
    return null;
  }

  TextStyle get _countdownStyle => const TextStyle(
    fontFamily: 'Poppins',
    fontSize: 36,
    fontWeight: FontWeight.w700,
    height: 1,
  );

  double get _previewElapsedProgress {
    final totalSeconds = _previewDuration.inSeconds;
    if (totalSeconds <= 0) return 1;
    final remaining = _previewRemaining.inSeconds.clamp(0, totalSeconds);
    return 1 - (remaining / totalSeconds);
  }

  Widget _ticketPerforation() {
    const inset = 14.0;
    const notch = 24.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth + inset * 2;

        return SizedBox(
          height: notch,
          child: OverflowBox(
            maxWidth: width,
            minWidth: width,
            alignment: Alignment.center,
            child: SizedBox(
              width: width,
              height: notch,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  const Positioned(
                    left: notch / 2,
                    right: notch / 2,
                    child: CustomPaint(
                      painter: _DashedDottedLinePainter(
                        color: Color(0xFFC8C8D2),
                      ),
                      child: SizedBox(height: 2),
                    ),
                  ),
                  const Positioned(
                    left: -notch / 2,
                    child: _PerforationNotch(),
                  ),
                  const Positioned(
                    right: -notch / 2,
                    child: _PerforationNotch(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _displayTrainType(String label) {
    final normalized = label.trim().toUpperCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    if (normalized == 'AC EMU') return 'AC-EMU';
    return normalized;
  }

  Widget _ticketStatusBadge() {
    final upcoming = _booking.status == 'upcoming' && !_booking.isExpired;
    final label = upcoming ? 'ACTIVE' : _booking.status.toUpperCase();
    final color = upcoming ? AppColors.completedGreen : AppColors.actionMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ticketPair(
    String leftLabel,
    String leftValue,
    String rightLabel,
    String rightValue,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _ticketField(leftLabel, leftValue)),
        SizedBox(width: 12),
        Expanded(child: _ticketField(rightLabel, rightValue, alignEnd: true)),
      ],
    );
  }

  Widget _ticketField(String label, String value, {bool alignEnd = false}) {
    final align = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final textAlign = alignEnd ? TextAlign.end : TextAlign.start;

    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          label,
          textAlign: textAlign,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.actionMuted,
          ),
        ),
        Text(
          value,
          textAlign: textAlign,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.logoDark,
          ),
        ),
      ],
    );
  }

  Widget _verticalDashedDivider({Color color = AppColors.authFieldIcon}) {
    return SizedBox(
      width: 1,
      child: CustomPaint(painter: _VerticalDashedLinePainter(color: color)),
    );
  }

  Widget _verticalRailLabel(String text, {bool hindi = false}) {
    return SizedBox(
      width: 22,
      child: Center(
        child: RotatedBox(
          quarterTurns: 3,
          child: Text(
            text,
            style: TextStyle(
              fontFamily: hindi ? 'NotoSans' : 'Poppins',
              fontSize: hindi ? 16 : 12,
              fontWeight: hindi ? FontWeight.w800 : FontWeight.w700,
              letterSpacing: 1,
              color: AppColors.authFieldIcon,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: AppColors.primary,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _contentBg,
        body: Column(
          children: [
            ColoredBox(
              color: AppColors.primary,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 18),
                  child: Row(
                    children: [
                      Material(
                        color: Colors.transparent,
                        shape: CircleBorder(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        child: InkWell(
                          onTap: () => Navigator.of(context).maybePop(),
                          customBorder: const CircleBorder(),
                          child: const SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Booking Details',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Mobile: $_mobile',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: Colors.transparent,
                        shape: CircleBorder(
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        child: const SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            Icons.confirmation_number_outlined,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: _contentBg,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: double.infinity,
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Text(
                          'Thank You $_userName, Happy Journey !',
                          textAlign: TextAlign.left,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: AppColors.authFieldIcon,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              decoration: const BoxDecoration(
                                color: AppColors.logoDark,
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(12),
                                  topRight: Radius.circular(12),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(height: 16, color: _previewAccent),
                                  IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        SizedBox(width: 4),
                                        _verticalRailLabel('INDIAN RAILWAYS'),
                                        SizedBox(width: 4),
                                        _verticalDashedDivider(),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 12,
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  'Dynamic preview will close in',
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w500,
                                                    color: AppColors.background,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                AnimatedCountdown(
                                                  remaining: _previewRemaining,
                                                  style: _countdownStyle,
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Ticket Booking Date & Time',
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w500,
                                                    color:
                                                        AppColors.authFieldIcon,
                                                  ),
                                                ),
                                                Text(
                                                  _booking
                                                      .formattedBookedOnDateTime,
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontSize: 24,
                                                    fontWeight: FontWeight.w500,
                                                    color: _dateOrange,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  _booking.receiptCode
                                                      .toUpperCase(),
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontSize: 10,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                                Text(
                                                  'Ticket is Non-Transferable',
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontSize: 12,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),

                                        _verticalDashedDivider(),
                                        SizedBox(width: 4),
                                        _verticalRailLabel(
                                          'भारतीय रेल',
                                          hindi: true,
                                        ),
                                        SizedBox(width: 4),
                                      ],
                                    ),
                                  ),
                                  LinearProgressIndicator(
                                    value: _previewElapsedProgress,
                                    minHeight: 4,
                                    backgroundColor: _contentBg,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          _previewAccent,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.only(
                                  bottomLeft: Radius.circular(12),
                                  bottomRight: Radius.circular(12),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      8,
                                      14,
                                      8,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    _booking
                                                        .ticketCategoryLabel,
                                                    style: const TextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color:
                                                          AppColors.actionMuted,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    _booking.utsReference,
                                                    style: const TextStyle(
                                                      fontFamily: 'Poppins',
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.logoDark,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            _ticketStatusBadge(),
                                          ],
                                        ),
                                        SizedBox(height: 8),
                                        _ticketPair(
                                          'Source',
                                          _booking.sourceStationName
                                              .toUpperCase(),
                                          'Destination',
                                          _booking.destinationStationName
                                              .toUpperCase(),
                                        ),
                                        SizedBox(height: 8),
                                        _ticketPair(
                                          'Distance',
                                          '${_booking.distanceKm.ceil()} km',
                                          'Booked on',
                                          _booking.formattedBookedOnLine,
                                        ),
                                        SizedBox(height: 8),
                                        _ticketPair(
                                          'Ticket Type',
                                          _booking.ticketTypeLabel
                                              .toUpperCase(),
                                          'Train Type',
                                          _displayTrainType(
                                            _booking.trainTypeLabel,
                                          ),
                                        ),
                                        SizedBox(height: 8),
                                        _ticketPair(
                                          'Class',
                                          _booking.travelClassLabel
                                              .toUpperCase(),
                                          'Fare',
                                          '₹${_booking.fullFare.toStringAsFixed(2)}',
                                        ),
                                        const SizedBox(height: 8),
                                        _ticketPair(
                                          'Valid From',
                                          _booking.formattedValidFrom,
                                          'Valid Upto',
                                          _booking.formattedValidTill,
                                        ),
                                        const SizedBox(height: 12),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color.fromARGB(
                                              255,
                                              247,
                                              244,
                                              244,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              SvgPicture.asset(
                                                'assets/icons/split_arrow.svg',
                                                width: 16,
                                                height: 16,
                                                colorFilter:
                                                    const ColorFilter.mode(
                                                      AppColors.logoDark,
                                                      BlendMode.srcIn,
                                                    ),
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                'Via: 1RT>>',
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.logoDark,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        _ticketPerforation(),
                                        const SizedBox(height: 4),
                                        _ticketPair(
                                          'Name',
                                          _userName,
                                          'Age',
                                          _ageLabel,
                                        ),
                                        const SizedBox(height: 12),
                                        _ticketPair(
                                          'ID Type*',
                                          'Govt. issued Icard',
                                          'ID Number',
                                          _booking.aadhaarNumber,
                                        ),
                                        const SizedBox(height: 4),
                                      ],
                                    ),
                                  ),
                                  Container(height: 16, color: _previewAccent),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.offeringPink,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Note: This ticket is non refundable. Ticket is stored locally on this device. Please do not change your handset or perform factory reset.',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color: Color.fromARGB(255, 255, 47, 44),
                                  height: 1.35,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  48,
                                  24,
                                  48,
                                  24,
                                ),
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    final size = constraints.maxWidth * 0.72;
                                    return Center(
                                      child: QrImageView(
                                        data: _qrCodeData,
                                        version: QrVersions.auto,
                                        size: size,
                                        backgroundColor: Colors.white,
                                        errorCorrectionLevel:
                                            QrErrorCorrectLevel.L,
                                        eyeStyle: const QrEyeStyle(
                                          eyeShape: QrEyeShape.square,
                                          color: Colors.black,
                                        ),
                                        dataModuleStyle:
                                            const QrDataModuleStyle(
                                              dataModuleShape:
                                                  QrDataModuleShape.square,
                                              color: Colors.black,
                                            ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                              ),
                              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Do you know?',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.logoDark,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'IR recovers only 57% of cost of travel on an average',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.authFieldIcon,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    "This ticket is booked on a personal user ID. It's "
                                    'sale/purchase is an offence u/s 143 of the Railways '
                                    'Act, 1989',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.authFieldIcon,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'For enquiry and integrated railway helpline. '
                                    'please dial 139.',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w400,
                                      color: AppColors.authFieldIcon,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 64),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedDottedLinePainter extends CustomPainter {
  const _DashedDottedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;

    const dash = 2.5;
    const gap = 2.0;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      final end = (x + dash).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedDottedLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _PerforationNotch extends StatelessWidget {
  const _PerforationNotch();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: const BoxDecoration(
        color: Color(0xFFECECEC),
        shape: BoxShape.circle,
      ),
    );
  }
}

class _VerticalDashedLinePainter extends CustomPainter {
  const _VerticalDashedLinePainter({required this.color});

  final Color color;

  static const _dashHeight = 5.0;
  static const _dashSpace = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;

    var y = 0.0;
    while (y < size.height) {
      final endY = (y + _dashHeight).clamp(0.0, size.height);
      canvas.drawLine(Offset(0, y), Offset(0, endY), paint);
      y += _dashHeight + _dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalDashedLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
