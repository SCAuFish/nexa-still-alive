import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:still_alive/hooks/use_interval.dart';
import 'package:still_alive/hooks/use_redux.dart';
import 'package:still_alive/utils/download_model.dart';
import 'package:still_alive/utils/nexa_sdk_bridge.dart';
import 'package:still_alive/utils/shared_preferences_util.dart';

class UseStillData {
  final Function() start;

  final Function() stop;

  final ValueNotifier<String> state;

  final UseIntervalData interval;
  final ValueNotifier<String> message;
  final ValueNotifier<int> totalDays;
  final ValueNotifier<int> lastTimestamp;

  UseStillData({
    required this.start,
    required this.stop,
    required this.state,
    required this.interval,
    required this.message,
    required this.totalDays,
    required this.lastTimestamp,
  });
}

Function saveDataFunc = (String message, String state) async {
  SharedPreferencesUtil.setString(SharedPreferencesKeys.message, message);
  SharedPreferencesUtil.setString(SharedPreferencesKeys.state, state);
  SharedPreferencesUtil.setInt(
    SharedPreferencesKeys.timestamp,
    DateTime.now().millisecondsSinceEpoch,
  );
  var totalDays =
      (await SharedPreferencesUtil.getInt(SharedPreferencesKeys.totalDays)) ??
      0;
  SharedPreferencesUtil.setInt(SharedPreferencesKeys.totalDays, totalDays + 1);
};

UseStillData useStill() {
  final state = useState("default");
  final message = useState("");
  final totalDays = useState<int>(0);
  final lastTimestamp = useState<int>(0);

  // Read role settings from Redux store
  final roleType = useReduxStore<int>((store) => store.roleType) ?? 0;
  final systemPrompt =
      useReduxStore<String>((store) => store.systemPrompt) ?? '';

  // Ref to hold analyzingFunc so onEnd can call it without circular deps.
  // manualStop flag prevents onEnd from triggering analysis when the user
  // taps stop — only auto-expiry (21s timer) should trigger via onEnd.
  final analyzingRef = useRef<Function?>(null);
  final manualStop = useRef(false);

  final analyzingFunc = useCallback(() async {
    await Future.delayed(Duration(seconds: 1), () {});
    await generateStream(
      await getModelDirectory(ModelName.LFM),
      getModelName(ModelName.LFM),
      roleType,
      systemPrompt,
      (String newState) {
        state.value = newState;
      },
      (String? chunk) {
        if (chunk != null) {
          message.value = chunk;
        }
      },
    );

    await saveDataFunc(message.value, state.value);
    final timestamp = await SharedPreferencesUtil.getInt(
      SharedPreferencesKeys.timestamp,
    );
    if (timestamp != null) {
      lastTimestamp.value = timestamp;
    }
    final totalDaysValue = await SharedPreferencesUtil.getInt(
      SharedPreferencesKeys.totalDays,
    );
    if (totalDaysValue != null) {
      totalDays.value = totalDaysValue;
    }
  }, [roleType, systemPrompt]);

  // Keep the ref in sync so the interval onEnd can access the latest version
  analyzingRef.value = analyzingFunc;

  useEffect(() {
    void func() async {
      final totalDaysValue = await SharedPreferencesUtil.getInt(
        SharedPreferencesKeys.totalDays,
      );
      if (totalDaysValue != null) {
        totalDays.value = totalDaysValue;
      }

      final timestamp = await SharedPreferencesUtil.getInt(
        SharedPreferencesKeys.timestamp,
      );
      if (timestamp != null) {
        lastTimestamp.value = timestamp;
        final diff = DateTime.now().millisecondsSinceEpoch - timestamp;
        if (diff > 1000 * 60 * 60 * 24) {
          state.value = "default";
          message.value = "";
        } else {
          state.value = "default";
          message.value = "";
        }
      }
    }

    func();
    return null;
  }, []);

  final interval = useInterval(
    delay: Duration(seconds: 1),
    limit: 21,
    onEnd: () {
      // onEnd fires for BOTH manual interval.end() and auto-expiry.
      // Only trigger analysis on auto-expiry (21s timer reached).
      if (!manualStop.value) {
        state.value = "analyzing";
        analyzingRef.value?.call();
      }
      manualStop.value = false;
    },
  );

  final start = useCallback(() async {
    if (interval.runing) {
      return;
    }
    state.value = "talking";
    try {
      // startNativeASR handles RECORD_AUDIO permission request and
      // starts the Android SpeechRecognizer. Throws PlatformException
      // if permission is denied or ASR is unavailable.
      await startNativeASR();
      interval.start();
    } on PlatformException catch (e) {
      debugPrint('ASR start failed: ${e.message}');
      state.value = "default";
    }
  }, []);

  final stop = useCallback(() async {
    if (!interval.runing) {
      return;
    }
    // Must speak for at least 3 seconds
    if (interval.frequency < 3) {
      manualStop.value = true;
      interval.end();
      state.value = "default";
      cancelNativeASR();
      return;
    }
    manualStop.value = true;
    interval.end();
    // Native SpeechRecognizer will be stopped inside generate,
    // and its transcription will be fed to the LLM.
    state.value = "analyzing";
    analyzingFunc();
  }, [interval, state, analyzingFunc]);

  return UseStillData(
    start: start,
    stop: stop,
    state: state,
    interval: interval,
    message: message,
    totalDays: totalDays,
    lastTimestamp: lastTimestamp,
  );
}
