import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// ================================================================
/// PAYMENT RECEIPT WIDGET — CLASSIC TICKET STYLE
/// ----------------------------------------------------------------
///   - Scheme row shows only the TYPE: "EMI" or "Diwali"
///     (the real scheme name is NOT shown).
///   - Payment date shows REAL date + time of the payment
///     when [paymentDateTime] is passed.
///   - Payment mode wraps properly ("Cash + UPI") and, for split
///     payments, [paymentBreakdown] shows the amount per mode.
///   - If [phoneNumber] is given (Android), "Send on WhatsApp" opens
///     that customer's chat directly with the receipt image attached.
///     Otherwise / on failure, falls back to the normal share sheet.
/// ================================================================
class PaymentReceiptWidget extends StatefulWidget {
  final String? receiptNumber;
  final String? customerName;
  final String? customerCode;

  /// Kept for compatibility. Only used to detect the type when
  /// [schemeType] is not given. The real name is never printed.
  final String? schemeName;

  /// 'EMI' or 'Diwali'. Printed on the receipt.
  final String? schemeType;

  final String? installmentLabel;
  final String? paidAmount; // already formatted, e.g. "₹5,000.00"
  final String? paymentMode; // e.g. "Cash", "UPI", "Cash + UPI"

  /// Optional per-mode amounts for split payments,
  /// e.g. {'Cash': '₹400.00', 'UPI': '₹600.00'}.
  /// Shown only when it has more than one entry.
  final Map<String, String>? paymentBreakdown;

  /// Already formatted date text (used when [paymentDateTime] is null).
  final String? paymentDate;

  /// REAL payment date + time. Pass DateTime.now() right after the
  /// payment is saved. Takes priority over [paymentDate].
  final DateTime? paymentDateTime;

  final String? remainingBalance; // already formatted
  final List<String>? coveredWeeks;

  /// Customer phone in international format without '+', e.g. 919876543210.
  final String? phoneNumber;

  /// Shown in the share text.
  final String companyName;

  /// Path to the logo asset.
  final String logoAssetPath;

  const PaymentReceiptWidget({
    super.key,
    this.receiptNumber,
    this.customerName,
    this.customerCode,
    this.schemeName,
    this.schemeType,
    this.installmentLabel,
    this.paidAmount,
    this.paymentMode,
    this.paymentBreakdown,
    this.paymentDate,
    this.paymentDateTime,
    this.remainingBalance,
    this.coveredWeeks,
    this.phoneNumber,
    this.companyName = 'Sri Murugan Chit',
    this.logoAssetPath = 'assets/images/logo.png',
  });

  @override
  State<PaymentReceiptWidget> createState() => _PaymentReceiptWidgetState();
}

class _PaymentReceiptWidgetState extends State<PaymentReceiptWidget> {
  static const MethodChannel _whatsAppChannel =
      MethodChannel('sri_murugan/whatsapp');

  final GlobalKey _receiptKey = GlobalKey();

  bool _isSharing = false;

  bool get _hasPhone =>
      widget.phoneNumber != null && widget.phoneNumber!.trim().isNotEmpty;

  // ============================================================
  // COLORS / STYLE
  // ============================================================

  static const _paper = Color(0xFFFFFDF6);
  static const _gold = Color(0xFFF6C244);
  static const _goldDark = Color(0xFFC99A2E);
  static const _black = Color(0xFF1A1A1A);
  static const _textDark = Color(0xFF111827);
  static const _textGrey = Color(0xFF5F5F5F);
  static const _dashGrey = Color(0xFFBFBFBF);

  static const _mono = TextStyle(fontFamily: 'Courier', letterSpacing: 0.2);

  // ============================================================
  // DISPLAY HELPERS
  // ============================================================

  /// EMI / Diwali only — never the real scheme name.
  String get _schemeTypeText {
    final type = widget.schemeType?.trim();
    if (type != null && type.isNotEmpty) {
      return type.toLowerCase().contains('diwali') ? 'Diwali' : 'EMI';
    }

    final name = widget.schemeName?.toLowerCase() ?? '';
    return name.contains('diwali') ? 'Diwali' : 'EMI';
  }

  /// "cash+upi" / "Cash,UPI" -> "Cash + UPI"
  String? get _paymentModeText {
    final raw = widget.paymentMode?.trim();
    if (raw == null || raw.isEmpty) return null;

    final parts = raw
        .split(RegExp(r'\s*[+,&/]\s*'))
        .where((e) => e.trim().isNotEmpty)
        .map((e) {
      final v = e.trim();
      return v.toLowerCase() == 'upi'
          ? 'UPI'
          : '${v[0].toUpperCase()}${v.substring(1)}';
    }).toList();

    return parts.join(' + ');
  }

  /// "Week 1, Week 2, Week 3" -> "3 Weeks" when chips are shown below
  String? get _installmentText {
    final weeks = widget.coveredWeeks;

    if (weeks != null && weeks.length > 1) {
      return '${weeks.length} Weeks';
    }

    return widget.installmentLabel;
  }

  /// Real date + time, e.g. 23-09-2026  04:35 PM
  String? get _paymentDateText {
    final dt = widget.paymentDateTime;

    if (dt != null) {
      final local = dt.toLocal();
      final d = local.day.toString().padLeft(2, '0');
      final m = local.month.toString().padLeft(2, '0');
      final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final h = hour12.toString().padLeft(2, '0');
      final min = local.minute.toString().padLeft(2, '0');
      final ampm = local.hour >= 12 ? 'PM' : 'AM';

      return '$d-$m-${local.year}  $h:$min $ampm';
    }

    return widget.paymentDate;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          key: _receiptKey,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: _buildReceiptCard(),
          ),
        ),
        const SizedBox(height: 14),
        _buildShareButton(),
      ],
    );
  }

  // ============================================================
  // RECEIPT CARD
  // ============================================================

  Widget _buildReceiptCard() {
    final breakdown = widget.paymentBreakdown;
    final showBreakdown = breakdown != null && breakdown.length > 1;

    return ClipPath(
      clipper: _ReceiptEdgeClipper(),
      child: Container(
        decoration: const BoxDecoration(color: _paper),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLogoHeader(),
            const SizedBox(height: 10),
            _buildDashedDivider(),
            const SizedBox(height: 12),
            _buildReceiptNumberBox(),
            const SizedBox(height: 12),
            _dottedRow('CUSTOMER', widget.customerName),
            _dottedRow('SCHEME', _schemeTypeText),
            // _dottedRow('INSTALLMENT / WEEK', _installmentText),
            _dottedRow('PAYMENT MODE', _paymentModeText),
            if (showBreakdown)
              ...breakdown.entries.map(
                (e) => _dottedRow('   ${e.key.toUpperCase()}', e.value,
                    small: true),
              ),
            _dottedRow('PAYMENT DATE', _paymentDateText),
            if (widget.coveredWeeks != null &&
                widget.coveredWeeks!.isNotEmpty) ...[
              const SizedBox(height: 6),
              _buildDashedDivider(),
              const SizedBox(height: 10),
              _buildWeeksCovered(),
            ],
            const SizedBox(height: 12),
            _buildDashedDivider(),
            const SizedBox(height: 12),
            _buildTotalPaidStub(),
            const SizedBox(height: 12),
            _buildDashedDivider(),
            const SizedBox(height: 10),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // LOGO HEADER
  // ============================================================

  Widget _buildLogoHeader() {
    return Column(
      children: [
        SizedBox(
          height: 90,
          child: Image.asset(
            widget.logoAssetPath,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Container(
              width: 90,
              height: 56,
              decoration: const BoxDecoration(
                color: _black,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.check, color: _gold, size: 26),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'PAYMENT RECEIPT',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            color: _textGrey,
            letterSpacing: 3,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // DASHED DIVIDER
  // ============================================================

  Widget _buildDashedDivider() {
    return SizedBox(
      height: 1,
      child: CustomPaint(
        painter: const _DashedLinePainter(color: _dashGrey),
        size: const Size(double.infinity, 1),
      ),
    );
  }

  // ============================================================
  // RECEIPT NUMBER BOX
  // ============================================================

  Widget _buildReceiptNumberBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border.all(color: _goldDark, width: 1.4),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          const Text(
            'RECEIPT NO.',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: _textGrey,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.receiptNumber ?? '-',
            style: _mono.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: _black,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LABEL ..... VALUE ROW
  // ============================================================

  double _textWidth(String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    return painter.width;
  }

  Widget _dottedRow(String label, String? value, {bool small = false}) {
    final display = (value == null || value.isEmpty) ? '-' : value;

    final labelStyle = _mono.copyWith(
      fontSize: small ? 11 : 12,
      fontWeight: FontWeight.w700,
      color: _textGrey,
    );

    final valueStyle = _mono.copyWith(
      fontSize: small ? 12.5 : 13.5,
      fontWeight: FontWeight.w900,
      color: _textDark,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelW = _textWidth(label, labelStyle);
          final valueW = _textWidth(display, valueStyle);

          // label + dots (min 24) + value must fit on ONE line
          final fits = labelW + valueW + 24 <= constraints.maxWidth;

          // ----- short value: LABEL ......... VALUE -----
          if (fits) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(label, style: labelStyle),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: 2,
                      left: 4,
                      right: 4,
                    ),
                    child: CustomPaint(
                      painter: const _DottedLeaderPainter(color: _dashGrey),
                      size: const Size(double.infinity, 1),
                    ),
                  ),
                ),
                Text(display, style: valueStyle),
              ],
            );
          }

          // ----- long value: label on top, value below (wraps) -----
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: labelStyle),
              const SizedBox(height: 3),
              Text(
                display,
                textAlign: TextAlign.right,
                softWrap: true,
                style: valueStyle,
              ),
            ],
          );
        },
      ),
    );
  }

  // ============================================================
  // WEEKS COVERED
  // ============================================================

  Widget _buildWeeksCovered() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'WEEKS COVERED',
          style: _mono.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
            color: _textGrey,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: widget.coveredWeeks!
              .map(
                (week) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    week,
                    style: _mono.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: _black,
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  // ============================================================
  // TOTAL PAID STUB
  // ============================================================

  Widget _buildTotalPaidStub() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: _black,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        children: [
          Text(
            'TOTAL PAID',
            style: _mono.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.paidAmount ?? '₹0.00',
            style: _mono.copyWith(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: _gold,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FOOTER
  // ============================================================

  Widget _buildFooter() {
    return Column(
      children: [
        Text(
          'THANK YOU FOR YOUR PAYMENT',
          textAlign: TextAlign.center,
          style: _mono.copyWith(
            fontSize: 11.5,
            letterSpacing: 1.5,
            color: _textGrey,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'This is a digitally generated receipt',
          textAlign: TextAlign.center,
          style: _mono.copyWith(
            fontSize: 9.5,
            letterSpacing: 0.4,
            color: _textGrey.withOpacity(0.85),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // SHARE / SEND BUTTON
  // ============================================================

  Widget _buildShareButton() {
    final idleLabel = (_hasPhone && Platform.isAndroid)
        ? 'Send on WhatsApp'
        : 'Share Receipt';

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isSharing ? null : _shareReceipt,
        icon: _isSharing
            ? const SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.share_rounded, size: 20),
        label: Text(_isSharing ? 'Preparing...' : idleLabel),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF25D366),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DIRECT SEND TO CUSTOMER'S WHATSAPP CHAT (Android)
  // Returns false silently -> caller falls back to share sheet.
  // ============================================================

  Future<bool> _sendDirectToWhatsApp(String filePath) async {
    if (!Platform.isAndroid) return false;
    if (!_hasPhone) return false;

    try {
      final result = await _whatsAppChannel.invokeMethod<bool>('sendImage', {
        'phone': widget.phoneNumber!.trim(),
        'path': filePath,
        'text': widget.companyName,
      });

      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  // ============================================================
  // CAPTURE + SEND
  // ============================================================

  Future<void> _shareReceipt() async {
    setState(() {
      _isSharing = true;
    });

    try {
      final boundary = _receiptKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;

      if (boundary == null) {
        throw Exception('Could not capture receipt');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);

      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        throw Exception('Could not encode receipt image');
      }

      final Uint8List pngBytes = byteData.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();

      final fileName =
          'receipt_${widget.receiptNumber ?? DateTime.now().millisecondsSinceEpoch}.png';

      final file = File('${tempDir.path}/$fileName');

      await file.writeAsBytes(pngBytes);

      // 1. Try: open the customer's WhatsApp chat directly (Android)
      final sent = await _sendDirectToWhatsApp(file.path);
      if (sent) return;

      // 2. Fallback: normal share sheet
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: widget.companyName,
        ),
      );
    } catch (e) {
      Get.snackbar(
        'Share Failed',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSharing = false;
        });
      }
    }
  }
}

/// ================================================================
/// PAINTERS / CLIPPERS
/// ================================================================

class _DashedLinePainter extends CustomPainter {
  final Color color;
  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + dashWidth, 0), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _DottedLeaderPainter extends CustomPainter {
  final Color color;
  const _DottedLeaderPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    const dotSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawCircle(Offset(x, size.height / 2), 0.6, paint);
      x += dotSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ReceiptEdgeClipper extends CustomClipper<Path> {
  static const double _zigzagHeight = 9;
  static const double _zigzagWidth = 16;

  @override
  Path getClip(Size size) {
    final path = Path();
    path.lineTo(0, 0);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height - _zigzagHeight);

    double x = size.width;
    bool up = true;
    while (x > 0) {
      final nextX = math.max(0.0, x - _zigzagWidth);
      final y = up ? size.height : size.height - _zigzagHeight;
      path.lineTo(nextX, y);
      up = !up;
      x = nextX;
    }

    path.lineTo(0, size.height - _zigzagHeight);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}