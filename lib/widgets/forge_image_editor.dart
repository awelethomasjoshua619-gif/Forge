import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import '../core/theme/forge_theme.dart';
import '../services/haptic_service.dart';

class _AspectPreset {
  final String label;
  final double ratio;
  const _AspectPreset(this.label, this.ratio);
}

/// Full-screen crop, proportion, zoom, and angle editor for Avatar and Banner images.
class ForgeImageEditor extends StatefulWidget {
  final XFile imageFile;
  final bool isAvatar;

  const ForgeImageEditor({
    super.key,
    required this.imageFile,
    required this.isAvatar,
  });

  /// Opens the editor and returns the cropped/rotated PNG bytes, or null if cancelled.
  static Future<Uint8List?> edit(
    BuildContext context, {
    required XFile imageFile,
    required bool isAvatar,
  }) {
    return Navigator.of(context, rootNavigator: true).push<Uint8List>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ForgeImageEditor(
          imageFile: imageFile,
          isAvatar: isAvatar,
        ),
      ),
    );
  }

  @override
  State<ForgeImageEditor> createState() => _ForgeImageEditorState();
}

class _ForgeImageEditorState extends State<ForgeImageEditor> {
  final GlobalKey _cropKey = GlobalKey();

  late List<_AspectPreset> _presets;
  late _AspectPreset _selectedPreset;

  double _scale = 1.0;
  double _baseScale = 1.0;
  Offset _offset = Offset.zero;
  Offset _baseOffset = Offset.zero;
  Offset _startFocal = Offset.zero;

  int _quarterTurns = 0; // 0, 1, 2, 3
  double _fineAngleDeg = 0.0; // -45 to +45
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _presets = widget.isAvatar
        ? const [
            _AspectPreset('1:1', 1.0),
            _AspectPreset('4:5', 4 / 5),
            _AspectPreset('3:4', 3 / 4),
          ]
        : const [
            _AspectPreset('3:1', 3.0),
            _AspectPreset('16:9', 16 / 9),
            _AspectPreset('2:1', 2.0),
            _AspectPreset('4:3', 4 / 3),
          ];
    _selectedPreset = _presets.first;
  }

  double get _totalRadians =>
      (_quarterTurns * math.pi / 2) + (_fineAngleDeg * math.pi / 180);

  void _resetTransform() {
    HapticService.selection();
    setState(() {
      _scale = 1.0;
      _offset = Offset.zero;
      _quarterTurns = 0;
      _fineAngleDeg = 0.0;
    });
  }

  Future<void> _exportCropped() async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    HapticService.medium();

    try {
      // Wait for current frame to settle cleanly
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) Navigator.of(context).pop(null);
        return;
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (!mounted) return;
      Navigator.of(context).pop(byteData?.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        setState(() => _isExporting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not process image. Please try again.'),
            backgroundColor: Color(0xFFFF6B6B),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: _isExporting ? null : () => Navigator.of(context).pop(null),
        ),
        title: Text(
          widget.isAvatar ? 'ADJUST AVATAR' : 'ADJUST BANNER',
          style: ForgeTheme.brandFont(
            fontSize: 14,
            letterSpacing: 1.2,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _isExporting ? null : _resetTransform,
            child: const Text(
              'Reset',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _isExporting ? null : _exportCropped,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                minimumSize: const Size(0, 36),
              ),
              child: _isExporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.black,
                      ),
                    )
                  : const Text(
                      'Done',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                    ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Interactive crop viewport
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: AspectRatio(
                  aspectRatio: _selectedPreset.ratio,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Actual exported crop region
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          widget.isAvatar && _selectedPreset.ratio == 1.0 ? 999 : 12,
                        ),
                        child: RepaintBoundary(
                          key: _cropKey,
                          child: Container(
                            color: const Color(0xFF111111),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onScaleStart: (details) {
                                _baseScale = _scale;
                                _baseOffset = _offset;
                                _startFocal = details.focalPoint;
                              },
                              onScaleUpdate: (details) {
                                setState(() {
                                  _scale = (_baseScale * details.scale).clamp(0.6, 5.0);
                                  _offset = _baseOffset +
                                      (details.focalPoint - _startFocal);
                                });
                              },
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..translateByDouble(_offset.dx, _offset.dy, 0.0, 1.0)
                                  ..rotateZ(_totalRadians)
                                  ..scaleByDouble(_scale, _scale, 1.0, 1.0),
                                child: Image.file(
                                  File(widget.imageFile.path),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  height: double.infinity,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Visual crop frame & rule-of-thirds overlay (not exported)
                      IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              widget.isAvatar && _selectedPreset.ratio == 1.0 ? 999 : 12,
                            ),
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: CustomPaint(
                            painter: _GridOverlayPainter(
                              isCircle: widget.isAvatar && _selectedPreset.ratio == 1.0,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Controls panel
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              MediaQuery.of(context).padding.bottom + 16,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF0E0E0E),
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Pinch to zoom · Drag to position',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
                const SizedBox(height: 12),

                // Angle slider + 90-degree rotate buttons
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Rotate Left 90°',
                      onPressed: () {
                        HapticService.selection();
                        setState(() => _quarterTurns = (_quarterTurns - 1) % 4);
                      },
                      icon: const Icon(Icons.rotate_left, color: Colors.white, size: 22),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Angle',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  HapticService.selection();
                                  setState(() => _fineAngleDeg = 0.0);
                                },
                                child: Text(
                                  '${_fineAngleDeg.toStringAsFixed(0)}°',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 2,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                            ),
                            child: Slider(
                              value: _fineAngleDeg,
                              min: -45,
                              max: 45,
                              activeColor: Colors.white,
                              inactiveColor: Colors.white24,
                              onChanged: (val) => setState(() => _fineAngleDeg = val),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Rotate Right 90°',
                      onPressed: () {
                        HapticService.selection();
                        setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
                      },
                      icon: const Icon(Icons.rotate_right, color: Colors.white, size: 22),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Proportion / Aspect ratio presets
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Proportion: ',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    ..._presets.map((preset) {
                      final selected = preset.label == _selectedPreset.label;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(preset.label),
                          selected: selected,
                          onSelected: (_) {
                            HapticService.selection();
                            setState(() => _selectedPreset = preset);
                          },
                          selectedColor: Colors.white,
                          backgroundColor: const Color(0xFF1C1C1E),
                          labelStyle: TextStyle(
                            color: selected ? Colors.black : Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                          side: BorderSide(
                            color: selected ? Colors.white : Colors.white24,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GridOverlayPainter extends CustomPainter {
  final bool isCircle;
  const _GridOverlayPainter({required this.isCircle});

  @override
  void paint(Canvas canvas, Size size) {
    if (isCircle) return;
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 0.7;

    for (var i = 1; i <= 2; i++) {
      final dx = size.width * (i / 3);
      final dy = size.height * (i / 3);
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), paint);
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridOverlayPainter oldDelegate) =>
      oldDelegate.isCircle != isCircle;
}
