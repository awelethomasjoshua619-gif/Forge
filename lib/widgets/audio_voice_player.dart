import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../core/theme/forge_theme.dart';
import '../services/haptic_service.dart';

class AudioVoicePlayer extends StatefulWidget {
  final String audioUrl;
  final Duration duration;
  final bool isVaultDisguised;
  final bool isFromMe;
  final void Function(String filePath)? onRecorded;

  const AudioVoicePlayer({
    super.key,
    required this.audioUrl,
    this.duration = const Duration(seconds: 28),
    this.isVaultDisguised = false,
    this.isFromMe = false,
    this.onRecorded,
  });

  @override
  State<AudioVoicePlayer> createState() => _AudioVoicePlayerState();
}

class _AudioVoicePlayerState extends State<AudioVoicePlayer> {
  // Playback state
  AudioPlayer? _audioPlayer;
  bool _isAudioSourceSet = false;
  StreamSubscription<PlayerState>? _playerStateSub;

  // Recording state
  AudioRecorder? _audioRecorder;
  bool _isRecording = false;
  Duration _recordDuration = Duration.zero;
  Timer? _recordTimer;
  String? _permissionError;
  String? _recordedFilePath;

  static const List<double> _waveformHeights = [
    0.4, 0.7, 0.3, 0.9, 0.6, 0.8, 1.0, 0.5, 0.9, 0.4,
    0.7, 0.8, 0.5, 0.9, 0.6, 0.3, 0.7, 1.0, 0.5, 0.8,
    0.4, 0.6, 0.9, 0.5, 0.8, 0.4, 0.7, 0.3, 0.6, 0.5,
  ];

  @override
  void initState() {
    super.initState();
    if (widget.audioUrl.isNotEmpty) {
      _initAudioPlayer();
    }
  }

  void _initAudioPlayer() {
    _audioPlayer = AudioPlayer();
    _playerStateSub = _audioPlayer!.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _audioPlayer?.seek(Duration.zero);
        _audioPlayer?.pause();
      }
      if (mounted) {
        setState(() {});
      }
    });
    _loadAudioSource();
  }

  Future<void> _loadAudioSource() async {
    if (_audioPlayer == null || _isAudioSourceSet) return;
    try {
      final url = widget.audioUrl;
      if (url.startsWith('http://') || url.startsWith('https://')) {
        await _audioPlayer!.setUrl(url);
      } else {
        await _audioPlayer!.setFilePath(url);
      }
      _isAudioSourceSet = true;
    } catch (e) {
      debugPrint('Error loading audio: $e');
    }
  }

  @override
  void didUpdateWidget(covariant AudioVoicePlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audioUrl != widget.audioUrl) {
      if (widget.audioUrl.isNotEmpty) {
        if (_audioPlayer == null) {
          _initAudioPlayer();
        } else {
          _isAudioSourceSet = false;
          _loadAudioSource();
        }
      } else {
        _audioPlayer?.dispose();
        _audioPlayer = null;
        _playerStateSub?.cancel();
        _playerStateSub = null;
        _isAudioSourceSet = false;
      }
    }
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    _audioPlayer?.dispose();
    _recordTimer?.cancel();
    _audioRecorder?.dispose();
    super.dispose();
  }

  // --- PLAYBACK ACTIONS ---
  Future<void> _togglePlay() async {
    HapticService.light();
    if (_audioPlayer == null) return;

    if (_audioPlayer!.playing) {
      await _audioPlayer!.pause();
    } else {
      if (!_isAudioSourceSet) {
        await _loadAudioSource();
      }
      if (_audioPlayer!.processingState == ProcessingState.completed) {
        await _audioPlayer!.seek(Duration.zero);
      }
      await _audioPlayer!.play();
    }
  }

  // --- RECORDING ACTIONS ---
  Future<void> _startRecording() async {
    HapticService.light();
    try {
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        if (mounted) {
          setState(() {
            _permissionError = 'Microphone permission required';
          });
        }
        return;
      }

      _audioRecorder ??= AudioRecorder();
      final tempDir = Directory.systemTemp;
      final fileName = 'voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final filePath = p.join(tempDir.path, fileName);

      await _audioRecorder!.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: filePath,
      );

      if (mounted) {
        setState(() {
          _isRecording = true;
          _permissionError = null;
          _recordDuration = Duration.zero;
          _recordedFilePath = null;
        });
        _recordTimer?.cancel();
        _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) {
            setState(() {
              _recordDuration += const Duration(seconds: 1);
            });
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _permissionError = 'Microphone permission required';
        });
      }
    }
  }

  Future<void> _stopRecording() async {
    HapticService.light();
    _recordTimer?.cancel();
    _recordTimer = null;
    try {
      final path = await _audioRecorder?.stop();
      if (mounted) {
        setState(() {
          _isRecording = false;
          _recordedFilePath = path;
        });
      }
      if (path != null && path.isNotEmpty) {
        widget.onRecorded?.call(path);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRecording = false;
        });
      }
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.audioUrl.isEmpty) {
      return _buildRecordMode(context);
    }
    return _buildPlaybackMode(context);
  }

  // --- RECORD MODE WIDGET ---
  Widget _buildRecordMode(BuildContext context) {
    final fgColor = widget.isFromMe ? Colors.white : ForgeTheme.textPrimary;

    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: _isRecording ? _stopRecording : _startRecording,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _isRecording ? Colors.redAccent : Colors.red,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (_isRecording) ...[
                const Icon(
                  Icons.fiber_manual_record,
                  color: Colors.redAccent,
                  size: 10,
                ),
                const SizedBox(width: 4),
                Text(
                  _formatDuration(_recordDuration),
                  style: TextStyle(
                    color: fgColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else if (_recordedFilePath != null) ...[
                Text(
                  'Recorded (${_formatDuration(_recordDuration)})',
                  style: TextStyle(
                    color: fgColor.withAlpha(200),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else ...[
                Text(
                  'Record Voice Note',
                  style: TextStyle(
                    color: fgColor.withAlpha(200),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
          if (_permissionError != null) ...[
            const SizedBox(height: 4),
            Text(
              _permissionError!,
              style: const TextStyle(
                color: Colors.redAccent,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (widget.isVaultDisguised) _buildVaultDisguisedBadge(),
        ],
      ),
    );
  }

  // --- PLAYBACK MODE WIDGET ---
  Widget _buildPlaybackMode(BuildContext context) {
    final fgColor = widget.isFromMe ? Colors.white : ForgeTheme.textPrimary;
    final waveActiveColor = Colors.white;
    final waveInactiveColor =
        widget.isFromMe ? Colors.white30 : ForgeTheme.border;
    final isPlaying = _audioPlayer?.playing ?? false;

    return Container(
      constraints: const BoxConstraints(maxWidth: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Play / Pause Circle
              GestureDetector(
                onTap: _togglePlay,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Animated Waveform & Duration StreamBuilder
              Expanded(
                child: StreamBuilder<Duration?>(
                  stream: _audioPlayer?.durationStream,
                  builder: (context, durationSnapshot) {
                    final totalDuration = durationSnapshot.data ??
                        _audioPlayer?.duration ??
                        widget.duration;

                    return StreamBuilder<Duration>(
                      stream: _audioPlayer?.positionStream,
                      builder: (context, positionSnapshot) {
                        final position = positionSnapshot.data ?? Duration.zero;
                        final totalMs = totalDuration.inMilliseconds;
                        final progress = totalMs > 0
                            ? (position.inMilliseconds / totalMs).clamp(0.0, 1.0)
                            : 0.0;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 20,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children:
                                    List.generate(_waveformHeights.length, (i) {
                                  final barProgress =
                                      i / _waveformHeights.length;
                                  final isActive = barProgress <= progress;
                                  final height = 20 * _waveformHeights[i];
                                  return Container(
                                    width: 2.5,
                                    height: height,
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? waveActiveColor
                                          : waveInactiveColor,
                                      borderRadius:
                                          BorderRadius.circular(1.5),
                                    ),
                                  );
                                }),
                              ),
                            ),
                            const SizedBox(height: 2),
                            // Elapsed / Total Time Text
                            Text(
                              '${_formatDuration(position)} / ${_formatDuration(totalDuration)}',
                              style: TextStyle(
                                color: fgColor.withAlpha(200),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),

          // Vault voice filter indicator
          if (widget.isVaultDisguised) _buildVaultDisguisedBadge(),
        ],
      ),
    );
  }

  Widget _buildVaultDisguisedBadge() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              'assets/icons/mask.svg',
              width: 14,
              height: 14,
              colorFilter:
                  const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            ),
            const SizedBox(width: 4),
            const Text(
              'Voice Filter Disguised',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

