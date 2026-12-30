import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';

// Auto-record outgoing sessions unless the user turned it off.
Future<void> applyAgentDefaults() async {
  if (bind.mainGetLocalOption(key: kOptionAllowAutoRecordOutgoing).isEmpty) {
    await bind.mainSetLocalOption(
        key: kOptionAllowAutoRecordOutgoing, value: 'Y');
  }
}
