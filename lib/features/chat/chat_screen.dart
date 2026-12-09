import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import 'chat_controller.dart';
import 'chat_message_bubble.dart';
import 'voice_service.dart';

/// Chat principal (spec §5.2): un solo hilo estilo bot, con voz y
/// adjuntos. Es la pantalla de inicio.
///
/// CA3: el texto crece carácter a carácter (streaming) y la vista sigue
/// al final mientras llega la respuesta. CA12: una petición dictada
/// termina en el mismo hilo. CA14: un mensaje sin confirmar se marca
/// como no enviado y se reenvía una sola vez.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  bool _recording = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(chatControllerProvider(widget.sessionId).notifier)
          .load();
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    ref
        .read(chatControllerProvider(widget.sessionId).notifier)
        .sendText(text);
  }

  Future<void> _toggleVoice() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context)!;
    final voice = ref.read(voiceServiceProvider);
    if (!_recording) {
      final started = await voice.start();
      if (!started) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.voiceUnavailable)));
        return;
      }
      setState(() => _recording = true);
    } else {
      setState(() => _recording = false);
      final audio = await voice.stop();
      if (audio != null) {
        await ref
            .read(chatControllerProvider(widget.sessionId).notifier)
            .sendAudio(audio);
      }
    }
  }

  /// Localized error text by typed error (NRA-6166 round 2).
  String _errorText(AppLocalizations l10n, AppError error) =>
      switch (error) {
        CredentialsError() => l10n.badCredentials,
        DatabaseMissingError() => l10n.dbMissing,
        UnauthorizedError() => l10n.sessionExpired,
        NotFoundError() => l10n.notFound,
        GatewayError() => l10n.gatewayDown,
        NetworkError() => l10n.noConnection,
        _ => l10n.incompleteResponse,
      };

  void _scrollToEnd() {
    if (!_scrollController.hasClients) return;
    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatControllerProvider(widget.sessionId));
    final l10n = AppLocalizations.of(context)!;
    final loaded = state is ChatLoaded ? state : null;
    // Scroll-follow (NRA-6112 review): every state change that adds
    // content sticks the view to the bottom while streaming.
    if (loaded != null && loaded.autoScroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(loaded == null || loaded.title.isEmpty
            ? l10n.chat
            : loaded.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.list),
            tooltip: l10n.sessions,
            onPressed: () => context.go('/sessions'),
          ),
          IconButton(
            icon: const Icon(Icons.description),
            tooltip: l10n.artifacts,
            onPressed: () => context.push(
              '/sessions/${widget.sessionId}/artifacts',
            ),
          ),
          IconButton(
            icon: const Icon(Icons.schedule),
            tooltip: l10n.jobs,
            onPressed: () => context.push('/sessions/${widget.sessionId}/jobs'),
          ),
        ],
      ),
      body: switch (state) {
        ChatLoading() => const Center(child: CircularProgressIndicator()),
        ChatError(:final error) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_errorText(l10n, error)),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref
                      .read(chatControllerProvider(widget.sessionId).notifier)
                      .load(),
                  child: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ChatLoaded() => Column(
            children: [
              Expanded(
                child: loaded!.messages.isEmpty
                    ? Center(child: Text(l10n.startWriting))
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(12),
                        itemCount: loaded.messages.length,
                        itemBuilder: (context, index) {
                          final message = loaded.messages[index];
                          return ChatMessageBubble(
                            message: message,
                            onRetry: message.failed
                                ? () => ref
                                    .read(chatControllerProvider(
                                            widget.sessionId)
                                        .notifier)
                                    .retryFailed(message.id)
                                : null,
                          );
                        },
                      ),
              ),
              if (loaded.isStreaming) const LinearProgressIndicator(),
              _InputBar(
                controller: _textController,
                enabled: !loaded.isStreaming,
                recording: _recording,
                onSend: _send,
                onAttach: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(l10n.attachmentUnavailable)),
                  );
                },
                onVoice: _toggleVoice,
              ),
            ],
          ),
      },
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.recording,
    required this.onSend,
    required this.onAttach,
    required this.onVoice,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool recording;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.attach_file),
            onPressed: enabled ? onAttach : null,
          ),
          IconButton(
            icon: Icon(recording ? Icons.stop_circle : Icons.mic),
            color: recording ? Theme.of(context).colorScheme.error : null,
            onPressed: enabled ? onVoice : null,
          ),
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              decoration: InputDecoration(
                hintText: l10n.writeMessageHint,
                border: InputBorder.none,
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.send),
            onPressed: enabled ? onSend : null,
          ),
        ],
      ),
    );
  }
}
