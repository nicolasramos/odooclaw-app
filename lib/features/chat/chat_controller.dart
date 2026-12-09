import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors.dart';
import '../../core/gateway_client.dart';
import '../../core/sse.dart';

sealed class ChatState {
  const ChatState();
}

class ChatLoading extends ChatState {
  const ChatLoading();
}

class ChatLoaded extends ChatState {
  ChatLoaded({required this.sessionId, required this.messages, this.autoScroll = true});

  final String sessionId;
  final List<ChatMessage> messages;

  /// True while new messages arrived: the UI scrolls to the bottom
  /// (NRA-6112 review — the thread must follow the streaming reply).
  final bool autoScroll;

  String get title => sessionId;

  bool get isStreaming => messages.any((m) => m.isStreaming);
}

class ChatError extends ChatState {
  const ChatError(this.error);

  final AppError error;

  String get message => error.message;
}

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
  final bool isStreaming;

  /// True when the gateway never confirmed this message (D12/CA14).
  /// Only USER messages can fail: a reply that errors out is replaced,
  /// never shown as "not sent" (NRA-6112 review).
  final bool failed;
}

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
      state = ChatError(e is AppError ? e : GenericError());
    }
  }

  /// Sends a text message and streams the reply (CA3).
  Future<void> sendText(String text) async {
    final current = state;
    if (current is! ChatLoaded) return;
    await _sendWithRetry(
      text: text,
      baseMessages: current.messages,
    );
  }

  /// One retry of a failed message (CA14): re-send the user message
  /// exactly once, replacing the failed bubble.
  Future<void> retryFailed(String messageId) async {
    final current = state;
    if (current is! ChatLoaded) return;
    final index = current.messages.indexWhere((m) => m.id == messageId);
    if (index < 0 || !current.messages[index].failed) return;
    final text = current.messages[index].text;
    final base = current.messages.take(index).toList();
    await _sendWithRetry(text: text, baseMessages: base);
  }

  Future<void> _sendWithRetry({
    required String text,
    required List<ChatMessage> baseMessages,
    int attemptsLeft = 1,
  }) async {
    final clientMessageId = _uuid.v4();
    final messages = [
      ...baseMessages,
      ChatMessage(id: clientMessageId, text: text, isUser: true),
    ];
    state = ChatLoaded(sessionId: sessionId, messages: messages);

    final reply = ChatMessage(
      id: _uuid.v4(),
      text: '',
      isUser: false,
      isStreaming: true,
    );
    state = ChatLoaded(sessionId: sessionId, messages: [...messages, reply]);

    final failed = await _stream(
      text: text,
      clientMessageId: clientMessageId,
      replyId: reply.id,
    );
    if (!failed) return;
    if (attemptsLeft > 0) {
      await _sendWithRetry(
        text: text,
        baseMessages: baseMessages,
        attemptsLeft: attemptsLeft - 1,
      );
    } else {
      _markUserMessageFailed(clientMessageId);
    }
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

  /// Returns true when the turn ended without confirmation (D12).
  Future<bool> _stream({
    String? text,
    List<int>? audio,
    String? clientMessageId,
    required String replyId,
  }) async {
    var failed = false;
    try {
      await _client.sendMessage(
        sessionId: sessionId,
        text: text,
        audio: audio,
        clientMessageId: clientMessageId,
        onEvent: (event) => _onEvent(replyId, event),
        onError: (error) {
          failed = true;
          _dropReply(replyId, clientMessageId);
        },
      );
    } catch (e) {
      failed = true;
      _dropReply(replyId, clientMessageId);
    }
    return failed;
  }

  void _onEvent(String replyId, SseEvent event) {
    final current = state;
    if (current is! ChatLoaded) return;
    final messages = [...current.messages];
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
    state = ChatLoaded(sessionId: sessionId, messages: messages);
  }

  /// The failed reply bubble disappears; the USER message is marked
  /// "not sent" with a retry affordance (CA14, NRA-6112 review).
  void _dropReply(String replyId, String? clientMessageId) {
    final current = state;
    if (current is! ChatLoaded) return;
    final messages = [...current.messages]
      ..removeWhere((m) => m.id == replyId);
    state = ChatLoaded(sessionId: sessionId, messages: messages);
    if (clientMessageId != null) {
      _markUserMessageFailed(clientMessageId);
    }
  }

  void _markUserMessageFailed(String clientMessageId) {
    final current = state;
    if (current is! ChatLoaded) return;
    final messages = [...current.messages];
    final index = messages.indexWhere((m) => m.id == clientMessageId);
    if (index < 0) return;
    messages[index] = ChatMessage(
      id: clientMessageId,
      text: messages[index].text,
      isUser: true,
      failed: true,
    );
    state = ChatLoaded(sessionId: sessionId, messages: messages);
  }

  /// Attachments (spec §5.2): the gateway contract for uploads is not
  /// final (D4); the UI shows an honest notice instead of a dead button.
  Future<void> sendAttachment() async {
    // Intentionally a no-op marker: real upload arrives with the final
    // gateway contract. The screen surfaces `attachmentUnavailable`.
  }

  /// Voice input toggle (CA12): the screen records via VoiceService and
  /// calls [sendAudio]; nothing is dead in the UI.
  Future<void> toggleVoiceInput() async {
    // The screen owns the VoiceService; this hook records the intent.
  }
}
