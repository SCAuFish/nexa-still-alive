import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:still_alive/const/image.dart';
import 'package:still_alive/hooks/use_still.dart';
import 'package:still_alive/widgets/setting_pannel.dart';

class HomePage extends HookWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final stillData = useStill();
    final state = stillData.state;
    final message = stillData.message;
    final totalDays = stillData.totalDays;
    final lastTimestamp = stillData.lastTimestamp;

    // Use useValueListenable to ensure reactive updates
    final stateValue = state.value;
    final messageValue = message.value;
    final totalDaysValue = totalDays.value;
    final lastTimestampValue = lastTimestamp.value;

    final image = useMemoized(() {
      final img = getImage(stateValue);
      debugPrint('[StillAlive] State changed: "$stateValue" → asset: "$img"');
      return img;
    }, [stateValue]);
    final tips = useMemoized(() {
      switch (stateValue) {
        case "default":
          return "Tap me to talk";
        case "analyzing":
          return "Analyzing...";
        case "talking":
          return "Tap to stop";
        default:
          return "";
      }
    }, [stateValue]);

    final interval = stillData.interval;

    // Format last seen time
    final lastSeenText = useMemoized(() {
      if (lastTimestampValue == 0) {
        return "Last seen: Never";
      }
      final timestampDate = DateTime.fromMillisecondsSinceEpoch(
        lastTimestampValue,
      );
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final timestampDay = DateTime(
        timestampDate.year,
        timestampDate.month,
        timestampDate.day,
      );

      if (timestampDay == today) {
        // Today
        final minute = timestampDate.minute.toString().padLeft(2, '0');
        final period = timestampDate.hour >= 12 ? 'PM' : 'AM';
        final displayHour = timestampDate.hour > 12
            ? (timestampDate.hour - 12).toString()
            : (timestampDate.hour == 0 ? '12' : timestampDate.hour.toString());
        return "Last seen: Today, $displayHour:$minute $period";
      } else {
        final diff = today.difference(timestampDay).inDays;
        if (diff == 1) {
          return "Last seen: Yesterday";
        } else {
          return "Last seen: $diff days ago";
        }
      }
    }, [lastTimestampValue]);

    // final interval = useInterval(
    //   delay: Duration(seconds: 1),
    //   limit: 21,
    //   onEnd: () {
    //     state.value = "analyzing";
    //   },
    // );

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            onPressed: () {
              showSettingPannel(context);
            },
            icon: Image.asset(
              'lib/assets/icon_setting.png',
              width: 14,
              height: 14,
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(),
          SizedBox(height: 60),
          Text(
            'Still Alive?',
            style: TextStyle(
              color: Color(0xff2B9AA1),
              fontSize: 34,
              fontWeight: FontWeight.w800,
            ),
          ),
          Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(),
                  SizedBox(height: 14),
                  Text(
                    'Tap & Whisper to check in',
                    style: TextStyle(
                      color: Color(0xff000000),
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  SizedBox(height: 100),
                  GestureDetector(
                    onTap: () {
                      if (stateValue == "default") {
                        stillData.start();
                      } else if (stateValue == "talking") {
                        stillData.stop();
                      }
                    },
                    child: Container(
                      width: 160,
                      height: 160,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        image: DecorationImage(image: AssetImage(image)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(height: 8),
                          SizedBox(
                            height: 24,
                            child: Text(
                              interval.runing ? '${interval.reciprocal!}S' : '',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            tips,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (messageValue.isNotEmpty)
                Positioned(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: SizedBox(
                      width: double.maxFinite,
                      height: 180,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(flex: 1, child: Row()),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                8,
                              ), // var(--Radius-200, 8px)
                              color: Color(
                                0xFFFDFDFB,
                              ), // var(--background-Secondary, #FDFDFB)
                              boxShadow: [
                                BoxShadow(
                                  color: Color.fromRGBO(28, 79, 84, 0.04),
                                  offset: Offset(0, 4),
                                  blurRadius: 6,
                                  spreadRadius: 2,
                                ),
                                BoxShadow(
                                  color: Color.fromRGBO(28, 79, 84, 0.12),
                                  offset: Offset(0, 8),
                                  blurRadius: 32,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 12,
                              children: [
                                Image.asset(
                                  "lib/assets/${stateValue}.png",
                                  width: 44,
                                  height: 44,
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    messageValue,
                                    style: TextStyle(fontSize: 16),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.only(left: 100),
                            child: Image.asset(
                              "lib/assets/bubble.png",
                              width: 36,
                            ),
                          ),
                          SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Spacer(),
          Padding(
            padding: EdgeInsetsGeometry.symmetric(horizontal: 46),
            child: Container(
              padding: EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Color(0xFFFCFCFC),
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(28, 79, 84, 0.15),
                    offset: Offset(0, 2),
                    blurRadius: 16,
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '🔥 ',
                              style: TextStyle(fontSize: 34),
                            ),
                            TextSpan(
                              text: '${totalDaysValue}',
                              style: TextStyle(
                                fontSize: 34,
                                color: Color(0xffDB805F),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Day streak',
                        style: TextStyle(
                          color: Color(0xff141414),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(lastSeenText),
                ],
              ),
            ),
          ),
          Spacer(),
        ],
      ),
    );
  }
}
