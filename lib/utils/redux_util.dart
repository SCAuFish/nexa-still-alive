import 'package:redux/redux.dart';
import 'package:still_alive/utils/shared_preferences_util.dart';

enum ReduxActions { changeSystemPrompt, changeRoleType }

class ReduxStore {
  String systemPrompt;
  int roleType;
  ReduxStore({required this.systemPrompt, required this.roleType});
}

class AnyActions<T> {
  final ReduxActions actions;

  T? payload;

  AnyActions(this.actions, [this.payload]);
}

ReduxStore counterReducer(ReduxStore state, dynamic action) {
  switch ((action as AnyActions).actions) {
    case ReduxActions.changeSystemPrompt:
      state.systemPrompt = action.payload;
      SharedPreferencesUtil.setString(
        SharedPreferencesKeys.systemPrompt,
        action.payload,
      );
      break;
    case ReduxActions.changeRoleType:
      state.roleType = action.payload;
      SharedPreferencesUtil.setInt(
        SharedPreferencesKeys.roleType,
        action.payload,
      );
      break;
  }
  return state;
}

class Reduxutil {
  static Future<void> init() async {
    String? systemPrompt = await SharedPreferencesUtil.getString(
      SharedPreferencesKeys.systemPrompt,
    );
    int? roleType = await SharedPreferencesUtil.getInt(
      SharedPreferencesKeys.roleType,
    );
    if (systemPrompt != null) {
      Reduxutil.dispatch(ReduxActions.changeSystemPrompt, systemPrompt);
    }
    if (roleType != null) {
      Reduxutil.dispatch(ReduxActions.changeRoleType, roleType);
    }
  }

  static Store<ReduxStore> store = Store<ReduxStore>(
    counterReducer,
    initialState: ReduxStore(systemPrompt: '', roleType: 0),
  );

  static void dispatch<T>(ReduxActions action, [T? data]) {
    Reduxutil.store.dispatch(AnyActions(action, data));
  }
}
