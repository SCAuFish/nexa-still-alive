import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

/// Bridge to native NexaSdk. Method channel name must match MainActivity.
const _channel = MethodChannel('com.example.still_alive/nexa_sdk');
const _eventChannel = EventChannel('com.example.still_alive/nexa_sdk_stream');

/// Calls native NexaSdk.getInstance().init(context).
Future<void> initNexaSdk() async {
  await _channel.invokeMethod<void>('init');
}

/// Starts Android's native SpeechRecognizer to transcribe speech in parallel
/// with the Flutter audio recording. Call this when the user starts recording.
Future<void> startNativeASR() async {
  await _channel.invokeMethod<void>('startASR');
}

/// Cancels the SpeechRecognizer without collecting results.
/// Call when recording is cancelled early (e.g. less than 3 seconds).
Future<void> cancelNativeASR() async {
  await _channel.invokeMethod<void>('cancelASR');
}

/// Runs native generateStreamFlow with ASR transcription + LLM emotion analysis.
/// [modelPath] is the directory containing the LLM model files.
/// [modelName] is the model file name.
/// [roleType] is 0=Roasting, 1=Caring, 2=Custom.
/// [systemPrompt] is the custom prompt (used when roleType==2).
/// [onStateUpdate] callback is called to update state (e.g. "analyzing", "death", etc.).
/// [onMessageUpdate] callback is called with each text chunk to update message (accumulated text).
/// Completes when generation is done.
Future<void> generateStream(
  String modelPath,
  String modelName,
  int roleType,
  String systemPrompt,
  void Function(String state) onStateUpdate,
  void Function(String? chunk) onMessageUpdate,
) async {
  final completer = Completer<void>();
  late StreamSubscription<String?> sub;
  String accumulatedMessage = '';

  sub = _eventChannel.receiveBroadcastStream().cast<String?>().listen(
    (chunk) {
      if (chunk != null) {
        try {
          // Parse JSON from native: {"type": "state"|"message", "value": "..."}
          final json = Map<String, dynamic>.from(
            const JsonDecoder().convert(chunk) as Map,
          );
          final type = json['type'] as String?;
          final value = json['value'] as String?;

          if (type == 'state') {
            // First callback: update state
            onStateUpdate(value ?? 'analyzing');
          } else if (type == 'message') {
            // Second callback: update message (accumulated text)
            onMessageUpdate(value);
          }
        } catch (e) {
          // If not JSON, treat as plain text message chunk (backward compatibility)
          accumulatedMessage += chunk;
          onMessageUpdate(accumulatedMessage);
        }
      } else {
        // Stream ended
        sub.cancel();
        if (!completer.isCompleted) completer.complete();
      }
    },
    onError: (Object e, StackTrace st) {
      sub.cancel();
      if (!completer.isCompleted) completer.completeError(e, st);
    },
  );

  // Update state to analyzing when starting
  onStateUpdate('analyzing');

  await _channel.invokeMethod<void>('generate', <String, dynamic>{
    'modelPath': modelPath,
    'modelName': modelName,
    'roleType': roleType,
    'systemPrompt': systemPrompt,
  });
  return completer.future;
}
