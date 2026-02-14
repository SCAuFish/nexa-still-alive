import 'dart:async';

import 'package:flutter_hooks/flutter_hooks.dart';

class UseIntervalData {
  final int frequency;

  final int? reciprocal;

  final Function() start;

  final Function() end;

  final bool runing;

  UseIntervalData({
    required this.frequency,
    required this.start,
    required this.end,
    this.reciprocal,
    required this.runing,
  });
}

UseIntervalData useInterval({
  required Duration delay,
  int? limit,
  Function()? onEnd,
}) {
  final frequency = useState(0);
  Timer? timer;

  final end = useCallback(() {
    if (timer != null) {
      timer!.cancel();
      frequency.value = 0;
      if (onEnd != null) {
        onEnd();
      }
    }
  }, [limit, delay]);
  final start = useCallback(() {
    end();
    frequency.value = frequency.value + 1;
    timer = Timer.periodic(delay, (timer) {
      frequency.value = frequency.value + 1;
      if (limit != null && frequency.value >= limit) {
        end();
      }
    });
    return () {
      end();
    };
  }, [limit, delay]);

  useEffect(() {
    return () {
      end();
    };
  }, []);

  return UseIntervalData(
    frequency: frequency.value,
    start: start,
    end: end,
    runing: frequency.value != 0,
    reciprocal: limit == null ? null : limit - frequency.value,
  );
}
