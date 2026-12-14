import 'dart:async';
import 'dart:convert';

/// One Server-Sent-Events frame from the gateway.
///
/// The wire format is `data: <json>\n\n` where the JSON carries a `type`
/// field (see docs/CONTRACT.md, D4). Unknown event types are ignored by
/// this parser (forward compatibility), so [SseEvent.type] is always one
/// of the known types when the parser emits it.
class SseEvent {
  const SseEvent(this.type, this.data);

  final String type;
  final Map<String, dynamic> data;

  @override
  String toString() => 'SseEvent($type, $data)';
}

const _knownTypes = {'delta', 'artifact', 'done', 'error'};

/// Parses a complete SSE body (all bytes at once) into events.
///
/// Broken JSON frames are skipped, not thrown: a truncated response must
/// degrade to "no events", never crash the chat screen.
List<SseEvent> parseSse(List<int> bytes) {
  final events = <SseEvent>[];
  for (final e in _parseAll(utf8.decode(bytes, allowMalformed: true))) {
    events.add(e);
  }
  return events;
}

Iterable<SseEvent> _parseAll(String text) sync* {
  var rest = text;
  while (true) {
    final idx = rest.indexOf('\n\n');
    final frame = idx < 0 ? rest : rest.substring(0, idx);
    if (idx < 0) {
      final e = _parseFrame(utf8.encode(frame));
      if (e != null) yield e;
      return;
    }
    final e = _parseFrame(utf8.encode(frame));
    if (e != null) yield e;
    rest = rest.substring(idx + 2);
  }
}

/// Parses an SSE stream, buffering across arbitrary chunk boundaries.
///
/// A frame is only emitted once its terminating blank line arrives, so an
/// event split mid-line across two TCP chunks is reassembled correctly.
/// A stream that ends without a trailing blank line drops the incomplete
/// frame (a truncated turn must not look complete — D12).
Stream<SseEvent> parseSseStream(Stream<List<int>> stream) async* {
  var buffer = <int>[];
  await for (final chunk in stream) {
    buffer.addAll(chunk);
    while (true) {
      final sep = _indexOfBlankLine(buffer);
      if (sep < 0) break;
      final frame = buffer.sublist(0, sep);
      buffer = buffer.sublist(sep + 2);
      final event = _parseFrame(frame);
      if (event != null) yield event;
    }
  }
  // Flush a final frame that ended without its trailing blank line.
  if (buffer.isNotEmpty) {
    final event = _parseFrame(buffer);
    if (event != null) yield event;
  }
}

/// Finds the index of the first blank-line separator (`\n\n`), or -1.
int _indexOfBlankLine(List<int> bytes) {
  for (var i = 0; i + 1 < bytes.length; i++) {
    if (bytes[i] == 0x0A && bytes[i + 1] == 0x0A) return i;
  }
  return -1;
}

SseEvent? _parseFrame(List<int> frameBytes) {
  final frame = utf8.decode(frameBytes, allowMalformed: true);
  final dataLines = <String>[];
  for (final line in const LineSplitter().convert(frame)) {
    if (line.startsWith(':')) continue; // comment / keepalive
    if (line.startsWith('data:')) {
      dataLines.add(line.substring(5).replaceFirst(RegExp('^ '), ''));
    }
    // retry:, id:, event: lines are ignored: the contract puts the type
    // inside the JSON payload (D4).
  }
  if (dataLines.isEmpty) return null;
  final raw = dataLines.join('\n');
  if (raw.trim().isEmpty) return null;
  dynamic json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    return null; // broken frame: skip, never throw
  }
  if (json is! Map<String, dynamic>) return null;
  final type = json['type'];
  if (type is! String || !_knownTypes.contains(type)) return null;
  return SseEvent(type, json);
}