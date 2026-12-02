import 'package:flutter/material.dart';

class CountryFlagWidget extends StatelessWidget {
  final String countryCode;
  final double width;
  final double height;
  final bool isCircle;

  const CountryFlagWidget({
    super.key,
    required this.countryCode,
    this.width = 34,
    this.height = 34,
    this.isCircle = true,
  });

  @override
  Widget build(BuildContext context) {
    final code = countryCode.toUpperCase();

    if (code == 'AUTO' || code == 'GLOBAL' || code.isEmpty) {
      return _buildAutoGlobe();
    }

    Widget flagContent;
    switch (code) {
      case 'GB':
      case 'UK':
        flagContent = CustomPaint(size: Size(width, height), painter: _UkFlagPainter());
        break;
      case 'AU':
        flagContent = CustomPaint(size: Size(width, height), painter: _AustraliaFlagPainter());
        break;
      case 'MA':
        flagContent = _buildMoroccoFlag();
        break;
      case 'DE':
        flagContent = _buildGermanyFlag();
        break;
      case 'SG':
        flagContent = _buildSingaporeFlag();
        break;
      case 'SA':
        flagContent = _buildSaudiFlag();
        break;
      case 'BD':
        flagContent = _buildBangladeshFlag();
        break;
      case 'CA':
        flagContent = _buildCanadaFlag();
        break;
      case 'US':
        flagContent = CustomPaint(size: Size(width, height), painter: _UsFlagPainter());
        break;
      case 'IN':
        flagContent = _buildIndiaFlag();
        break;
      case 'ET':
        flagContent = _buildEthiopiaFlag();
        break;
      default:
        flagContent = _buildEmojiFallback(code);
    }

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(height / 2),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: flagContent,
    );
  }

  Widget _buildAutoGlobe() {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(height / 2),
        border: Border.all(color: const Color(0xFFBAE6FD), width: 1.2),
      ),
      child: const Center(
        child: Icon(
          Icons.public_rounded,
          color: Color(0xFF0284C7),
          size: 20,
        ),
      ),
    );
  }

  Widget _buildSaudiFlag() {
    return Container(
      color: const Color(0xFF006C35),
      child: Center(
        child: Icon(
          Icons.mosque_rounded,
          color: Colors.white,
          size: height * 0.45,
        ),
      ),
    );
  }

  Widget _buildBangladeshFlag() {
    return Container(
      color: const Color(0xFF006A4E),
      child: Center(
        child: Container(
          width: width * 0.46,
          height: width * 0.46,
          decoration: const BoxDecoration(
            color: Color(0xFFF42A41),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _buildCanadaFlag() {
    return Row(
      children: [
        Expanded(flex: 1, child: Container(color: const Color(0xFFFF0000))),
        Expanded(
          flex: 2,
          child: Container(
            color: Colors.white,
            child: Center(
              child: Icon(
                Icons.eco_rounded,
                color: const Color(0xFFFF0000),
                size: height * 0.52,
              ),
            ),
          ),
        ),
        Expanded(flex: 1, child: Container(color: const Color(0xFFFF0000))),
      ],
    );
  }

  Widget _buildIndiaFlag() {
    return Column(
      children: [
        Expanded(child: Container(color: const Color(0xFFFF9933))),
        Expanded(
          child: Container(
            color: Colors.white,
            child: Center(
              child: Container(
                width: height * 0.28,
                height: height * 0.28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF000080), width: 1.5),
                ),
              ),
            ),
          ),
        ),
        Expanded(child: Container(color: const Color(0xFF138808))),
      ],
    );
  }

  Widget _buildEthiopiaFlag() {
    return Column(
      children: [
        Expanded(child: Container(color: const Color(0xFF078930))),
        Expanded(
          child: Container(
            color: const Color(0xFFFCDD09),
            child: Center(
              child: Container(
                width: height * 0.34,
                height: height * 0.34,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F47AF),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.star, color: const Color(0xFFFCDD09), size: height * 0.24),
              ),
            ),
          ),
        ),
        Expanded(child: Container(color: const Color(0xFFDA121A))),
      ],
    );
  }

  Widget _buildMoroccoFlag() {
    return Container(
      color: const Color(0xFFC1272D),
      child: Center(
        child: Icon(
          Icons.star_rate_rounded,
          color: const Color(0xFF006233),
          size: height * 0.55,
        ),
      ),
    );
  }

  Widget _buildGermanyFlag() {
    return Column(
      children: [
        Expanded(child: Container(color: const Color(0xFF000000))),
        Expanded(child: Container(color: const Color(0xFFDD0000))),
        Expanded(child: Container(color: const Color(0xFFFFCC00))),
      ],
    );
  }

  Widget _buildSingaporeFlag() {
    return Column(
      children: [
        Expanded(
          child: Container(
            color: const Color(0xFFED2939),
            padding: const EdgeInsets.only(left: 5),
            alignment: Alignment.centerLeft,
            child: const Icon(
              Icons.nightlight_round,
              color: Colors.white,
              size: 10,
            ),
          ),
        ),
        Expanded(child: Container(color: Colors.white)),
      ],
    );
  }

  Widget _buildEmojiFallback(String code) {
    final emoji = code.length == 2
        ? String.fromCharCodes(code.codeUnits.map((c) => 0x1F1E6 + (c - 65)))
        : '🌐';
    return Container(
      color: const Color(0xFFF1F5F9),
      alignment: Alignment.center,
      child: Text(
        emoji,
        style: TextStyle(fontSize: height * 0.58),
      ),
    );
  }
}

class _UsFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final redPaint = Paint()..color = const Color(0xFFB22234);
    final whitePaint = Paint()..color = Colors.white;
    final bluePaint = Paint()..color = const Color(0xFF3C3B6E);

    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), whitePaint);
    final stripeH = h / 7.0;
    for (int i = 0; i < 7; i += 2) {
      canvas.drawRect(Rect.fromLTWH(0, i * stripeH, w, stripeH), redPaint);
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.46, h * 0.54), bluePaint);
    for (int r = 0; r < 3; r++) {
      for (int c = 0; c < 3; c++) {
        canvas.drawCircle(
          Offset(w * (0.09 + c * 0.13), h * (0.12 + r * 0.14)),
          1.2,
          whitePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _UkFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()..color = const Color(0xFF012169);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final whiteDiagonalPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = h * 0.28
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(w, h), whiteDiagonalPaint);
    canvas.drawLine(Offset(w, 0), Offset(0, h), whiteDiagonalPaint);

    final redDiagonalPaint = Paint()
      ..color = const Color(0xFFC8102E)
      ..strokeWidth = h * 0.12
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, Offset(w, h), redDiagonalPaint);
    canvas.drawLine(Offset(w, 0), Offset(0, h), redDiagonalPaint);

    final whiteCrossPaint = Paint()..color = Colors.white;
    canvas.drawRect(Rect.fromLTWH(w * 0.36, 0, w * 0.28, h), whiteCrossPaint);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.32, w, h * 0.36), whiteCrossPaint);

    final redCrossPaint = Paint()..color = const Color(0xFFC8102E);
    canvas.drawRect(Rect.fromLTWH(w * 0.41, 0, w * 0.18, h), redCrossPaint);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.38, w, h * 0.24), redCrossPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _AustraliaFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bgPaint = Paint()..color = const Color(0xFF00008B);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    final cantonWidth = w * 0.48;
    final cantonHeight = h * 0.52;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, cantonWidth, cantonHeight));
    _UkFlagPainter().paint(canvas, Size(cantonWidth, cantonHeight));
    canvas.restore();

    final starPaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(w * 0.24, h * 0.78), 2.0, starPaint);
    canvas.drawCircle(Offset(w * 0.76, h * 0.28), 1.6, starPaint);
    canvas.drawCircle(Offset(w * 0.86, h * 0.46), 1.6, starPaint);
    canvas.drawCircle(Offset(w * 0.76, h * 0.78), 1.8, starPaint);
    canvas.drawCircle(Offset(w * 0.64, h * 0.52), 1.6, starPaint);
    canvas.drawCircle(Offset(w * 0.81, h * 0.58), 1.3, starPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
