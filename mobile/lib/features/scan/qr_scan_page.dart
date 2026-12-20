import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/api/mobile_api_client.dart';
import '../../core/ui/brand_glyph.dart';
import '../../core/ui/app_theme.dart';

enum ScanMode { marcacion, visita }

class QrScanPage extends StatefulWidget {
  const QrScanPage({super.key, required this.client, required this.mode});

  final MobileApiClient client;
  final ScanMode mode;

  @override
  State<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends State<QrScanPage> {
  final _controller = MobileScannerController();
  bool _processing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing || capture.barcodes.isEmpty) return;
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    final token = Uri.tryParse(raw)?.queryParameters['token'] ?? raw;
    setState(() => _processing = true);
    await _controller.stop();

    try {
      final path = widget.mode == ScanMode.marcacion
          ? '/marcaciones/validar-qr'
          : '/visitas/validar-qr';
      final response = await widget.client.post(path, {'token': token});
      if (response['confirmado'] != true) throw StateError(response['mensaje']);
      if (!mounted) return;
      await _chooseAction(token, response);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message.toString()
                  : MobileApiClient.messageFor(error),
            ),
          ),
        );
        setState(() => _processing = false);
        await _controller.start();
      }
    }
  }

  Future<void> _chooseAction(
    String token,
    Map<String, dynamic> response,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (context) {
        if (widget.mode == ScanMode.visita) {
          final action = response['accion'] as String;
          final label = action == 'ingreso'
              ? 'Registrar ingreso de visita'
              : 'Registrar salida de visita';
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    response['local'] as String,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, action),
                    child: Text(label),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          );
        }

        final options = (response['acciones'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Elige tu marcación',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...options.map(
                (item) => ListTile(
                  enabled: item['habilitada'] == true,
                  title: Text(item['etiqueta'] as String),
                  subtitle: item['motivo'] == null
                      ? null
                      : Text(item['motivo'] as String),
                  onTap: () => Navigator.pop(context, item['tipo'] as String),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        );
      },
    );

    if (action == null) {
      if (mounted) {
        setState(() => _processing = false);
        await _controller.start();
      }
      return;
    }

    try {
      final path = widget.mode == ScanMode.marcacion
          ? '/marcaciones'
          : '/visitas';
      final postResponse = await widget.client.post(path, {
        if (widget.mode == ScanMode.marcacion)
          'confirmacion_token': response['confirmacion_token'],
        if (widget.mode == ScanMode.visita) 'token': token,
        'accion': action,
      });
      if (!mounted) return;
      final data = widget.mode == ScanMode.marcacion
          ? postResponse['marcacion'] as Map<String, dynamic>
          : postResponse['visita'] as Map<String, dynamic>;
      await _showConfirmation(data);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(MobileApiClient.messageFor(error))),
        );
        setState(() => _processing = false);
        await _controller.start();
      }
    }
  }

  Future<void> _showConfirmation(Map<String, dynamic> data) async {
    final captureKey = GlobalKey();
    final title = widget.mode == ScanMode.marcacion
        ? (data['confirmacion'] as Map<String, dynamic>)['evento'] as String
        : data['mensaje'] as String;

    await showDialog<void>(
      context: context,
      builder: (context) => RepaintBoundary(
        key: captureKey,
        child: AlertDialog(
          icon: const BrandGlyph(
            BrandGlyphKind.check,
            color: Color(0xff7ef0ae),
            size: 48,
            strokeWidth: 2.2,
          ),
          title: Text(title),
          content: Text(
            'Registrado a las ${data['hora']}.\nLa operación fue guardada correctamente.',
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _shareCapture(captureKey, title),
              icon: const BrandGlyph(
                BrandGlyphKind.share,
                color: Color(0xff91c3ff),
                size: 19,
              ),
              label: const Text('Compartir'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Listo'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareCapture(GlobalKey captureKey, String title) async {
    try {
      final boundary =
          captureKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData?.buffer.asUint8List();
      if (bytes == null) return;

      await SharePlus.instance.share(
        ShareParams(
          text: 'DIM SUM EXPRESS · $title',
          files: [
            XFile.fromData(Uint8List.fromList(bytes), mimeType: 'image/png'),
          ],
          fileNameOverrides: ['marcacion-dimsum.png'],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo preparar la imagen para compartir.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: .28),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: const SizedBox.shrink(),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          const Center(child: _ScannerFrame()),
          if (_processing)
            const ColoredBox(
              color: Colors.black54,
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _ScannerFrame extends StatefulWidget {
  const _ScannerFrame();

  @override
  State<_ScannerFrame> createState() => _ScannerFrameState();
}

class _ScannerFrameState extends State<_ScannerFrame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulse,
    builder: (_, __) => SizedBox(
      width: 260,
      height: 260,
      child: CustomPaint(painter: _ScannerCornersPainter(_pulse.value)),
    ),
  );
}

class _ScannerCornersPainter extends CustomPainter {
  const _ScannerCornersPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.accentBlue
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final length = 38 + (progress * 8);
    const inset = 8.0;
    final w = size.width - inset;
    final h = size.height - inset;
    canvas
      ..drawLine(
        Offset(inset, inset + length),
        Offset(inset, inset),
        paint,
      )
      ..drawLine(
        Offset(inset, inset),
        Offset(inset + length, inset),
        paint,
      )
      ..drawLine(Offset(w - length, inset), Offset(w, inset), paint)
      ..drawLine(Offset(w, inset), Offset(w, inset + length), paint)
      ..drawLine(Offset(inset, h - length), Offset(inset, h), paint)
      ..drawLine(Offset(inset, h), Offset(inset + length, h), paint)
      ..drawLine(Offset(w - length, h), Offset(w, h), paint)
      ..drawLine(Offset(w, h - length), Offset(w, h), paint);
    final scanY = inset + ((h - inset) * progress);
    canvas.drawLine(Offset(inset + 12, scanY), Offset(w - 12, scanY), paint..color = AppColors.accentBlue.withValues(alpha: .35));
  }

  @override
  bool shouldRepaint(covariant _ScannerCornersPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
