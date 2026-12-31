import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';
import '../theme/a3eyn_theme.dart';

class QrCodeBox extends StatelessWidget {
  final String data;
  final double size;

  const QrCodeBox({
    super.key,
    required this.data,
    this.size = 190,
  });

  @override
  Widget build(BuildContext context) {
    final qrCode = QrCode(
      payload: QrPayload.fromString(data.isEmpty ? 'http://127.0.0.1:8787' : data),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    );
    final qrImage = QrImage(qrCode);

    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: A3eynColors.gold, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: A3eynColors.accentOrange.withValues(alpha: 0.22),
            blurRadius: 20,
            spreadRadius: 1,
          ),
        ],
      ),
      child: CustomPaint(
        painter: _QrMatrixPainter(qrImage),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  final QrImage qrImage;

  _QrMatrixPainter(this.qrImage);

  @override
  void paint(Canvas canvas, Size size) {
    final count = qrImage.moduleCount;
    if (count <= 0) return;

    final cell = size.width / count;
    final darkPaint = Paint()
      ..color = A3eynColors.primaryNavy
      ..style = PaintingStyle.fill;
    final finderAccentPaint = Paint()
      ..color = A3eynColors.accentOrange
      ..style = PaintingStyle.fill;

    for (int row = 0; row < count; row++) {
      for (int col = 0; col < count; col++) {
        if (!qrImage.isDark(row, col)) continue;

        final isFinderCenter = (row >= 2 && row <= 4 && col >= 2 && col <= 4) ||
            (row >= 2 && row <= 4 && col >= count - 5 && col <= count - 3) ||
            (row >= count - 5 && row <= count - 3 && col >= 2 && col <= 4);

        final rect = Rect.fromLTWH(
          col * cell,
          row * cell,
          cell + 0.35,
          cell + 0.35,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.22)),
          isFinderCenter ? finderAccentPaint : darkPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.qrImage.moduleCount != qrImage.moduleCount;
}
