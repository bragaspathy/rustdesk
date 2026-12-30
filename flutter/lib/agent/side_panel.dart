import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/widgets/chat_page.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:get/get.dart';

import 'applications_tab.dart';
import 'data_connection.dart';
import 'events_tab.dart';
import 'performance_tab.dart';
import 'processes_tab.dart';
import 'services_tab.dart';
import 'system_info.dart';
import 'tool_commands.dart';
import 'tools_view.dart';

/// [remote] with the tools and the chat docked at its right, chat below. The
/// row stays when both are closed, or opening one would rebuild the remote
/// picture from zero. [CanvasModel.sidePanelWidth] is also what the picture and
/// the mouse mapping use.
Widget withSidePanel(FFI ffi, Widget remote) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: remote),
        Obx(() {
          final canvas = ffi.canvasModel;
          final tools = canvas.toolsOpen.value;
          final chat = canvas.chatOpen.value;
          if (!tools && !chat) return const SizedBox.shrink();
          return SizedBox(
            width: canvas.sidePanelWidth,
            child: Builder(
              builder: (context) => Material(
                // The app's themes set `background`, not `surface`.
                // ignore: deprecated_member_use
                color: Theme.of(context).colorScheme.background,
                child: Column(
                  children: [
                    if (tools)
                      Expanded(
                        key: const ValueKey('tools'),
                        flex: 3,
                        child: ToolsView(
                          tools: _tools(ffi),
                          onClose: () => canvas.toolsOpen.value = false,
                        ),
                      ),
                    if (tools && chat) const Divider(height: 1),
                    if (chat)
                      Expanded(
                        key: const ValueKey('chat'),
                        flex: 2,
                        child: Column(
                          children: [
                            PanelHeader('Chat',
                                onClose: ffi.chatModel.hideChatWindowOverlay),
                            Expanded(child: ChatPage(chatModel: ffi.chatModel)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );

const _toolIcons = {
  'Service status': Icons.info_outline,
  'Network check': Icons.lan_outlined,
  'Flush DNS': Icons.cleaning_services_outlined,
  'Restart service': Icons.restart_alt,
  'Reboot': Icons.power_settings_new,
  'Uninstall': Icons.delete_outline,
};

List<ToolItem> _tools(FFI ffi) {
  final platform = ffi.ffiModel.pi.platform;

  Future<T> run<T>(String? cmd, T? Function(String output) parse) async {
    if (cmd == null) throw 'Not available for this operating system.';
    final parsed = parse(await runAgentDataCommand(ffi, cmd));
    return parsed ?? (throw const FormatException('No data'));
  }

  ToolItem data<T extends Object>(
          String label,
          IconData icon,
          Map<String, String> commands,
          T? Function(String output) parse,
          Widget Function(T data) builder) =>
      ToolItem(
          label,
          icon,
          (_) => AgentDataView<T>(
              load: () => run(commands[platform], parse), builder: builder));

  return [
    data('Performance', Icons.speed, kSystemInfoCommands, SystemInfo.parse,
        (info) => PerformanceTab(info: info)),
    data('Applications', Icons.apps, kSystemInfoCommands, SystemInfo.parse,
        (info) => ApplicationsTab(apps: info.apps)),
    data('Processes', Icons.memory, kProcessCommands, ProcessInfo.parseList,
        (processes) => ProcessesTab(processes: processes)),
    data('Services', Icons.settings_outlined, kServiceCommands,
        ServiceInfo.parseList, (services) => ServicesTab(services: services)),
    data('Events', Icons.event_note, kEventLogCommands, EventLogData.parse,
        (events) => EventsTab(data: events)),
    for (final e in (kToolCommands[platform] ?? const {}).entries)
      ToolItem(
          e.key,
          _toolIcons[e.key] ?? Icons.build,
          (_) => ToolOutputView(
              label: e.key,
              warning: kToolWarnings[e.key],
              run: () => run(e.value, parseToolOutput))),
  ];
}
