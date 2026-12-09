import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import 'chat_controller.dart';
import 'chat_message_bubble.dart';

/// Chat principal (spec §5.2): un solo hilo estilo bot, con voz y
/// adjuntos. Es la pantalla de inicio.
///
/// CA3: el texto crece carácter a carácter (streaming). CA12: una petición
/// dictada termina en el mismo hilo. CA14: un mensaje sin confirmar se
/// marca como no enviado y se reenvía una sola vez.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();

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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatControllerProvider(widget.sessionId));
    final loaded = state is ChatLoaded ? state : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(loaded == null || loaded.title.isEmpty
            ? 'Chat'
            : loaded.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.description),
            tooltip: AppLocalizations.of(context)!.artifacts,
            onPressed: () =>
                Navigator.of(context).pushNamed('/artifacts'),
          ),
          IconButton(
            icon: const Icon(Icons.schedule),
            tooltip: AppLocalizations.of(context)!.jobs,
            onPressed: () => Navigator.of(context).pushNamed('/jobs'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: loaded == null || loaded.messages.isEmpty
                ? Center(child: Text(AppLocalizations.of(context)!.startWriting))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: loaded.messages.length,
                    itemBuilder: (context, index) {
                      final message = loaded.messages[index];
                      return ChatMessageBubble(message: message);
                    },
                  ),
          ),
          if (loaded?.isStreaming ?? false) const LinearProgressIndicator(),
          _InputBar(
            controller: _textController,
            enabled: !(loaded?.isStreaming ?? false),
            onSend: _send,
            onAttach: () => ref
                .read(chatControllerProvider(widget.sessionId).notifier)
                .sendAttachment(),
            onVoice: () => ref
                .read(chatControllerProvider(widget.sessionId).notifier)
                .toggleVoiceInput(),
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.enabled,
    required this.onSend,
    required this.onAttach,
    required this.onVoice,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.attach_file),
            onPressed: enabled ? onAttach : null,
          ),
          IconButton(
            icon: const Icon(Icons.mic),
            onPressed: enabled ? onVoice : null,
          ),
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              decoration: const InputDecoration(
                hintText: 'Escribe un mensaje…',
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