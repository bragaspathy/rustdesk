import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

// Keep chat history on disk so it survives restarts.
Future<void> appendChatLog(String peerId, String dir, String text) async {
  try {
    final base = await getApplicationSupportDirectory();
    final f = File('${base.path}${Platform.pathSeparator}chat_history.log');
    await f.writeAsString(
        '${DateTime.now().toIso8601String()}\t$peerId\t$dir\t${text.replaceAll('\n', ' ')}\n',
        mode: FileMode.append,
        flush: true);
  } catch (e) {
    debugPrint('chat log write failed: $e');
  }
}
