import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/forge_theme.dart';
import '../../models/chat.dart';
import '../../services/brotherhood_realtime_service.dart';
import '../../services/storage_service.dart';
import '../../services/translate_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/language_provider.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/audio_voice_player.dart';
import '../../services/haptic_service.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String roomId;
  const ChatRoomScreen({super.key, required this.roomId});

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      BrotherhoodRealtimeService.instance.markRoomAsRead(widget.roomId);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    _controller.clear();

    final currentUser = ref.read(currentUserProvider);
    final senderId = currentUser?.id ?? 'user-me';

    BrotherhoodRealtimeService.instance.sendMessage(
      roomId: widget.roomId,
      content: text,
      senderId: senderId,
    );

    setState(() => _sending = false);
    _scrollToBottom();
  }

  void _openVoiceRecorder() {
    HapticService.medium();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ForgeTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: ForgeTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Text(
              'Record Voice Note',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ForgeTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            AudioVoicePlayer(
              audioUrl: '',
              onRecorded: (recordedPath) async {
                Navigator.pop(ctx);
                final currentUser = ref.read(currentUserProvider);
                final senderId = currentUser?.id ?? '';
                final audioUrl = await StorageService.instance.uploadAudio(File(recordedPath));
                if (audioUrl != null && mounted) {
                  BrotherhoodRealtimeService.instance.sendMessage(
                    roomId: widget.roomId,
                    content: audioUrl,
                    senderId: senderId,
                    type: 'audio',
                  );
                  _scrollToBottom();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messagesAsync = ref.watch(brotherhoodMessagesProvider(widget.roomId));
    final roomsAsync = ref.watch(brotherhoodRoomsProvider);
    final rooms = roomsAsync.value ?? [];
    final room = rooms.firstWhere(
      (r) => r.id == widget.roomId,
      orElse: () => ChatRoom(
        id: widget.roomId,
        name: 'Brother',
        isDirect: true,
      ),
    );
    final currentUser = ref.watch(currentUserProvider);
    final myId = currentUser?.id ?? 'user-me';
    final title = room.displayName(myId);
    final avatar = room.displayAvatar(myId);
    final otherMember = room.members.isNotEmpty
        ? room.members.firstWhere(
            (m) => m.id != myId,
            orElse: () => room.members.first,
          )
        : null;

    // Auto-scroll on new message
    ref.listen(brotherhoodMessagesProvider(widget.roomId), (_, next) {
      if (next.hasValue) _scrollToBottom();
    });

    return Scaffold(
      backgroundColor: ForgeTheme.background,
      appBar: AppBar(
        backgroundColor: ForgeTheme.surfaceWhite,
        foregroundColor: ForgeTheme.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: const BackButton(color: ForgeTheme.textPrimary),
        titleSpacing: 0,
        title: InkWell(
          onTap: () {
            if (room.isDirect && otherMember != null && otherMember.id.isNotEmpty) {
              context.push('/profile/${otherMember.id}', extra: otherMember);
            }
          },
          child: Row(
            children: [
              AvatarWidget(
                name: title,
                avatarUrl: avatar,
                size: 38,
                isGroup: !room.isDirect,
                isOnline: room.isOnline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: ForgeTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: room.isOnline ? ForgeTheme.accentGreen : ForgeTheme.textMuted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          room.isOnline ? 'Online now' : 'Active recently',
                          style: TextStyle(
                            color: room.isOnline ? ForgeTheme.accentGreen : ForgeTheme.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert, color: ForgeTheme.textSecondary),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (e, _) => Center(child: Text(e.toString())),
              data: (messages) {
                if (messages.isEmpty) {
                  return const Center(
                    child: Text(
                      'Start the conversation with your brother.',
                      style: TextStyle(color: ForgeTheme.textMuted),
                    ),
                  );
                }
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (_, i) {
                    final msg = messages[i];
                    final isMe = msg.senderId == 'user-me';
                    return _MessageBubble(message: msg, isMe: isMe);
                  },
                );
              },
            ),
          ),
          _InputBar(
            controller: _controller,
            sending: _sending,
            onSend: _send,
            onVoiceSend: _openVoiceRecorder,
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends ConsumerStatefulWidget {
  final ChatMessage message;
  final bool isMe;

  const _MessageBubble({
    required this.message,
    required this.isMe,
  });

  @override
  ConsumerState<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends ConsumerState<_MessageBubble> {
  String? _translatedText;
  bool _isTranslating = false;
  bool _showTranslated = false;

  Future<void> _translate() async {
    if (_isTranslating) return;
    final lang = ref.read(languageProvider);
    if (lang.code == 'en') return; // already in English default

    setState(() => _isTranslating = true);
    final result = await TranslateService.translate(
      text: widget.message.content,
      to: lang.code,
      from: 'en',
    );
    if (mounted) {
      setState(() {
        _translatedText = result;
        _showTranslated = true;
        _isTranslating = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    // Auto-translate incoming (not mine) messages if toggle is on
    if (!widget.isMe) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final autoTranslate = ref.read(autoTranslateProvider);
        final lang = ref.read(languageProvider);
        if (autoTranslate && lang.code != 'en') {
          _translate();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // React to auto-translate toggle changes
    ref.listen(autoTranslateProvider, (prev, next) {
      if (!widget.isMe && next && _translatedText == null) {
        _translate();
      }
      if (!next) setState(() => _showTranslated = false);
    });

    final message = widget.message;
    final isMe = widget.isMe;

    final isSystem = message.type == 'system' || message.senderId == 'system';
    if (isSystem) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: ForgeTheme.slateDark.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          message.content,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: ForgeTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    final timeStr = DateFormat('hh:mm a').format(message.createdAt);
    final displayText = (_showTranslated && _translatedText != null)
        ? _translatedText!
        : message.content;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          top: 3,
          bottom: 3,
          left: isMe ? 50 : 0,
          right: isMe ? 0 : 50,
        ),
        child: GestureDetector(
          onLongPress: () {
            HapticFeedback.lightImpact();
            Clipboard.setData(ClipboardData(text: message.content));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Message copied'),
                duration: Duration(seconds: 1),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isMe ? ForgeTheme.bubbleOut : ForgeTheme.surfaceWhite,
              border: isMe ? null : Border.all(color: ForgeTheme.border, width: 0.8),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(isMe ? 18 : 4),
                bottomRight: Radius.circular(isMe ? 4 : 18),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (message.type == 'audio')
                  AudioVoicePlayer(
                    audioUrl: message.content,
                    isFromMe: isMe,
                    isVaultDisguised: false,
                  )
                else
                  Text(
                    displayText,
                    style: TextStyle(
                      color: isMe ? Colors.white : ForgeTheme.textPrimary,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                // Translate button / status for non-mine text messages
                if (!isMe && message.type != 'audio') ...[
                  const SizedBox(height: 4),
                  if (_isTranslating)
                    const SizedBox(
                      width: 10,
                      height: 10,
                      child: CircularProgressIndicator(strokeWidth: 1.5, color: ForgeTheme.textMuted),
                    )
                  else
                    GestureDetector(
                      onTap: () {
                        HapticService.light();
                        if (_showTranslated) {
                          setState(() => _showTranslated = false);
                        } else if (_translatedText != null) {
                          setState(() => _showTranslated = true);
                        } else {
                          _translate();
                        }
                      },
                      child: Text(
                        _showTranslated ? '🌐 Show original' : '🌐 Translate',
                        style: const TextStyle(
                          color: ForgeTheme.textMuted,
                          fontSize: 10,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      timeStr,
                      style: TextStyle(
                        color: (isMe ? Colors.white : ForgeTheme.textSecondary).withValues(alpha: 0.6),
                        fontSize: 10,
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      Icon(
                        message.isRead ? Icons.done_all : Icons.done,
                        size: 13,
                        color: message.isRead ? ForgeTheme.accentGreen : Colors.white70,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onVoiceSend;

  const _InputBar({
    required this.controller,
    required this.sending,
    required this.onSend,
    required this.onVoiceSend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ForgeTheme.surfaceWhite,
        border: const Border(top: BorderSide(color: ForgeTheme.border, width: 0.8)),
      ),
      padding: EdgeInsets.fromLTRB(
        12,
        8,
        12,
        8 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                maxLines: 4,
                minLines: 1,
                style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Message brother…',
                  hintStyle: const TextStyle(color: ForgeTheme.textMuted),
                  filled: true,
                  fillColor: ForgeTheme.background,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Send 60s Voice Note',
              icon: const Icon(Icons.mic_rounded, color: Colors.white, size: 24),
              onPressed: onVoiceSend,
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onSend,
              child: Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.send_rounded, color: Colors.black, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

