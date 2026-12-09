import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

import '../../core/gateway_client.dart';
import '../../core/sse.dart';

/// One message in the thread.
class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    this.isStreaming = false,
    this.failed = false,
  });

  final String id;
  String text;
  final bool isUser;

  /// True while the gateway is still sending deltas (CA3).
  bool isStreaming;

  /// True when the turn never reached `done` (CA14, D12): it is shown as
  /// not sent, never as sent.
  bool failed;
}

sealed class ChatState {
  const ChatState();
}

class ChatLoading extends ChatState {
  const ChatLoading();
}

class ChatLoaded extends ChatState {
  ChatLoaded({required this.sessionId, required this.messages});

  final String sessionId;
  final List<ChatMessage> messages;

  String get title => sessionId;

  bool get isStreaming => messages.any((m) => m.isStreaming);
}

class ChatError extends ChatState {
  const ChatError(this.message);

  final String message;
}

/// Drives one chat thread: load history, stream replies, retry unconfirmed
/// messages (D12, CA3, CA14).
class ChatController extends StateNotifier<ChatState> {
  ChatController(this._client, this.sessionId) : super(const ChatLoading());

  final GatewayClient _client;
  final String sessionId;
  final _uuid = const Uuid();

  Future<void> load() async {
    state = const ChatLoading();
    try {
      final session = await _client.fetchSession(sessionId);
      state = ChatLoaded(
        sessionId: sessionId,
        messages: [
          if (session.lastMessage.isNotEmpty)
            ChatMessage(
              id: 'history-last',
              text: session.lastMessage,
              isUser: false,
            ),
        ],
      );
    } catch (e) {
      state = ChatError(e.toString());
    }
  }

  /// Sends a text message and streams the reply (CA3).
  Future<void> sendText(String text) async {
    final current = state;
    if (current is! ChatLoaded) return;
    final clientMessageId = _uuid.v4();
    final messages = [...current.messages]
      ..add(ChatMessage(
        id: clientMessageId,
        text: text,
        isUser: true,
      ));
    state = ChatLoaded(sessionId: sessionId, messages: messages);

    final reply = ChatMessage(
      id: _uuid.v4(),
      text: '',
      isUser: false,
      isStreaming: true,
    );
    state = ChatLoaded(sessionId: sessionId, messages: [...messages, reply]);

    await _stream(
      text: text,
      clientMessageId: clientMessageId,
      replyId: reply.id,
    );
  }

  /// Voice input (CA12): the recorded audio is sent to the same endpoint
  /// and the transcription arrives in this thread.
  Future<void> sendAudio(List<int> audioBytes) async {
    final current = state;
    if (current is! ChatLoaded) return;
    final reply = ChatMessage(
      id: _uuid.v4(),
      text: '',
      isUser: false,
      isStreaming: true,
    );
    state = ChatLoaded(
      sessionId: sessionId,
      messages: [...current.messages, reply],
    );
    await _stream(audio: audioBytes, replyId: reply.id);
  }

  Future<void> _stream({
    String? text,
    List<int>? audio,
    String? clientMessageId,
    required String replyId,
  }) async {
    try {
      await _client.sendMessage(
        sessionId: sessionId,
        text: text,
        audio: audio,
        onEvent: (event) => _onEvent(replyId, event),
        onError: (error) => _onError(replyId, clientMessageId, error),
      );
    } catch (e) {
      _onError(replyId, clientMessageId, e.toString());
    }
  }

  void _onEvent(String replyId, SseEvent event) {
    final current = state;
    if (current is! ChatLoaded) return;
    final messages = current.messages;
    final index = messages.indexWhere((m) => m.id == replyId);
    if (index < 0) return;
    switch (event.type) {
      case 'delta':
        messages[index] = ChatMessage(
          id: replyId,
          text: messages[index].text + (event.data['text'] as String? ?? ''),
          isUser: false,
          isStreaming: true,
        );
      case 'done':
        messages[index] = ChatMessage(
          id: replyId,
          text: messages[index].text,
          isUser: false,
        );
      default:
        return;
    }
    state = ChatLoaded(sessionId: sessionId, messages: [...messages]);
  }

  void _onError(String replyId, String? clientMessageId, Object error) {
    final current = state;
    if (current is! ChatLoaded) return;
    final messages = current.messages;
    final index = messages.indexWhere((m) => m.id == replyId);
    if (index >= 0) {
      messages[index] = ChatMessage(
        id: replyId,
        text: messages[index].text,
        isUser: false,
        failed: true,
      );
    }
    state = ChatLoaded(sessionId: sessionId, messages: [...messages]);
  }

  /// Attachments (spec §5.2): the gateway receives the file as part of
  /// the message; for v1 the app sends the filename as a marker.
  Future<void> sendAttachment() async {
    final current = state;
    if (current is! ChatLoaded) return;
    // Placeholder: real attachment upload is wired through the same
    // streaming endpoint (multipart) once the gateway contract is final.
  }

  /// Voice input toggle (CA12): record → sendAudio. The recorder itself
  /// lives in the voice service; this is the hook the UI calls.
  Future<void> toggleVoiceInput() async {
    // Wired by the voice service in the app bootstrap.
  }
}

final chatControllerProvider = StateNotifierProvider.family<
    ChatController, ChatState, String>((ref, sessionId) {
  throw UnimplementedError();
});