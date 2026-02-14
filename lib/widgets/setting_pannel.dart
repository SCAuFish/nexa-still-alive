import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:still_alive/hooks/use_redux.dart';
import 'package:still_alive/utils/redux_util.dart';

void showSettingPannel(BuildContext context) {
  showGeneralDialog(
    barrierColor: Colors.transparent,
    context: context,
    barrierDismissible: true,
    barrierLabel: "TopModal",
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) {
      return Align(
        alignment: Alignment.topCenter,
        child: Material(
          color: Colors.transparent,
          child: SettingPannelContent(),
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, -1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
        child: child,
      );
    },
  );
}

class SettingPannelContent extends HookWidget {
  const SettingPannelContent({super.key});

  @override
  Widget build(BuildContext context) {
    final selected = useReduxStore((store) => store.roleType);
    final systemPrompt = useReduxStore((store) => store.systemPrompt);
    final textEditingController = useTextEditingController(text: systemPrompt);
    final update = useState(false);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(12),
          bottomRight: Radius.circular(12),
        ),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(28, 79, 84, 0.15),
            offset: Offset(0, 2),
            blurRadius: 16,
            spreadRadius: 0,
          ),
        ],
      ),
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top),
      child: Padding(
        padding: const EdgeInsets.only(
          left: 24,
          top: 24,
          right: 24,
          bottom: 12,
        ),
        child: Column(
          spacing: 12,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Color(0xffe7e7e7),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                spacing: 4,
                children: [
                  SettingItem(
                    selected: selected == 0,
                    onTap: () =>
                        Reduxutil.dispatch(ReduxActions.changeRoleType, 0),
                    title: 'Roasting',
                    icon: '😏 🙃',
                  ),
                  SettingItem(
                    selected: selected == 1,
                    onTap: () =>
                        Reduxutil.dispatch(ReduxActions.changeRoleType, 1),
                    title: 'Caring',
                    icon: '☺️ 🌸',
                  ),
                  SettingItem(
                    selected: selected == 2,
                    onTap: () =>
                        Reduxutil.dispatch(ReduxActions.changeRoleType, 2),
                    title: 'Custom',
                    icon: '🧮 🔮',
                  ),
                ],
              ),
            ),
            if (selected == 2) ...[
              Text(
                'Set Custom Prompt',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              TextField(
                onChanged: (value) {
                  update.value = !update.value;
                },
                controller: textEditingController,
                keyboardType: TextInputType.multiline,
                maxLines: 4,
                minLines: 4,
                decoration: InputDecoration(
                  hintText: "Customize character here...",
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xffE7E7E7)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xffE7E7E7)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  contentPadding: EdgeInsets.all(12),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    style: ButtonStyle(
                      shape: WidgetStateProperty.all(
                        RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                          side: BorderSide(color: Color(0xff454545)),
                        ),
                      ),
                    ),
                    child: Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: textEditingController.text.isEmpty
                        ? null
                        : () {
                            Reduxutil.dispatch(
                              ReduxActions.changeSystemPrompt,
                              textEditingController.text,
                            );
                            Navigator.pop(context);
                          },
                    style: ButtonStyle(
                      foregroundColor: WidgetStateProperty.all(Colors.white),
                      backgroundColor: WidgetStateProperty.resolveWith((state) {
                        if (state.contains(WidgetState.disabled)) {
                          return Color(0xffADADAD);
                        }
                        return Color(0xff454545);
                      }),
                    ),
                    child: Text('Save change'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SettingItem extends HookWidget {
  const SettingItem({
    super.key,
    required this.selected,
    required this.onTap,
    required this.title,
    required this.icon,
  });

  final bool selected;
  final Function() onTap;
  final String title;
  final String icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: 1,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            children: [
              Text(icon),
              Text(
                title,
                style: TextStyle(
                  color: Color(0xff676767),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
