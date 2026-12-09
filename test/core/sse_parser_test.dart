import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:odooclaw_app/core/sse.dart';

void main() {
  group('SseParser — happy path', () {
    test('parses a complete event from a single chunk', () {
      final events = parseSse(utf8.encode('data: {"type":"delta","text":"hi"}\n\n'));
      expect(events, hasLength(1));
      expect(events.single.type, 'delta');
      expect(events.single.data['text'], 'hi');
    });

    test('parses multiple events from one chunk', () {
      final chunk = 'data: {"type":"delta","text":"a"}\n\n'
          'data: {"type":"delta","text":"b"}\n\n'
          'data: {"type":"done","session_id":"s1","message_id":100}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events, hasLength(3));
      expect(events[0].type, 'delta');
      expect(events[2].type, 'done');
      expect(events[2].data['session_id'], 's1');
    });

    test('handles event split across two TCP chunks', () async {
      final stream = Stream.fromIterable([
        utf8.encode('data: {"type":"delta","text":"he'),
        utf8.encode('llo"}\n\ndata: {"type":"done"}\n\n'),
      ]);
      final events = await parseSseStream(stream).toList();
      expect(events, hasLength(2));
      expect(events[0].data['text'], 'hello');
      expect(events[1].type, 'done');
    });

    test('handles a single event split mid-line', () async {
      final stream = Stream.fromIterable([
        utf8.encode('data: {"type":"del'),
        utf8.encode('ta","text":"x"}'),
        utf8.encode('\n\n'),
      ]);
      final events = await parseSseStream(stream).toList();
      expect(events, hasLength(1));
      expect(events.single.data['text'], 'x');
    });

    test('parses events with unknown fields and types without breaking', () {
      final chunk = 'data: {"type":"delta","text":"ok","future_field":42,"unknown":true}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events, hasLength(1));
      expect(events.single.type, 'delta');
      expect(events.single.data['text'], 'ok');
      expect(events.single.data['future_field'], 42);
    });

    test('ignores non-data SSE lines (comments, retry, id, event)', () {
      final chunk = ': keepalive\n\n'
          'retry: 5000\n'
          'id: 42\n'
          'event: message\n'
          'data: {"type":"done"}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events, hasLength(1));
      expect(events.single.type, 'done');
    });

    test('handles a broken/truncated JSON line without throwing', () {
      final events = parseSse(utf8.encode('data: {broken json\n\n'));
      expect(events, isEmpty);
    });
  });

  group('SseParser — error and stream-end states', () {
    test('error event mid-stream is surfaced', () {
      final chunk = 'data: {"type":"delta","text":"a"}\n\n'
          'data: {"type":"error","code":"gateway_down","message":"boom"}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events, hasLength(2));
      expect(events.last.type, 'error');
      expect(events.last.data['code'], 'gateway_down');
    });

    test('stream closed without done is NOT a success', () async {
      final stream = Stream.fromIterable([
        utf8.encode('data: {"type":"delta","text":"partial"}\n\n'),
      ]);
      final events = await parseSseStream(stream).toList();
      // No done event: the caller must treat this as an incomplete turn.
      expect(events.where((e) => e.type == 'done'), isEmpty);
    });

    test('unknown event type is ignored without throwing', () {
      final chunk = 'data: {"type":"mystery","data":"x"}\n\n'
          'data: {"type":"done"}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events, hasLength(1));
      expect(events.single.type, 'done');
    });

    test('empty stream yields no events', () async {
      final events = await parseSseStream(const Stream.empty()).toList();
      expect(events, isEmpty);
    });
  });

  group('SseParser — done semantics', () {
    test('done is the only valid end of a turn', () {
      // The client contract: a turn is complete only when `done` arrives.
      final chunk = 'data: {"type":"delta","text":"answer"}\n\n'
          'data: {"type":"done","session_id":"s1","message_id":7}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events.last.type, 'done');
      expect(events.last.data['session_id'], 's1');
      expect(events.last.data['message_id'], 7);
    });

    test('events after done are still parsed (tolerant)', () {
      final chunk = 'data: {"type":"done"}\n\n'
          'data: {"type":"delta","text":"late"}\n\n';
      final events = parseSse(utf8.encode(chunk));
      expect(events, hasLength(2));
      expect(events.first.type, 'done');
      expect(events.last.data['text'], 'late');
    });
  });
}