import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Voice input service (D5, CA12).
///
/// Records audio and hands it to the chat controller, which sends it to
/// the same streaming endpoint (multipart). No voice model on the device:
/// the gateway transcribes with the existing `Transcriber`.
class VoiceService {
  VoiceService(this._recorder);

  final AudioRecorder _recorder;
  String? _recordingPath;

  bool _isRecording = false;

  bool get isRecording => _isRecording;

  /// Starts recording to a temp file. Returns false if permission denied.
  Future<bool> start() async {
    if (_isRecording) return false;
    if (!await _recorder.hasPermission(request: true)) return false;
    final dir = await getTemporaryDirectory();
    _recordingPath =
        '${dir.path}/odooclaw_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: _recordingPath!,
    );
    _isRecording = true;
    return true;
  }

  /// Stops recording and returns the audio bytes.
  Future<List<int>?> stop() async {
    if (!_isRecording) return null;
    final path = await _recorder.stop();
    _isRecording = false;
    if (path == null) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<void> dispose() async {
    await _recorder.dispose();
  }
}

final voiceServiceProvider = Provider<VoiceService>((ref) {
  final service = VoiceService(AudioRecorder());
  ref.onDispose(service.dispose);
  return service;
});