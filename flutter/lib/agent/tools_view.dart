// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'package:flutter/material.dart';

import 'performance_tab.dart';

class ToolItem {
  final String label;
  final IconData icon;
  final WidgetBuilder builder;
  const ToolItem(this.label, this.icon, this.builder);
}

/// Menu at the left, details of the chosen tool at the right. A tool is built
/// when first chosen and then keeps its data.
class ToolsView extends StatefulWidget {
  final List<ToolItem> tools;
  final VoidCallback onClose;
  const ToolsView({Key? key, required this.tools, required this.onClose})
      : super(key: key);

  @override
  State<ToolsView> createState() => _ToolsViewState();
}

class _ToolsViewState extends State<ToolsView> {
  int _selected = 0;
  final Set<int> _opened = {0};

  @override
  Widget build(BuildContext context) {
    final tools = widget.tools;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 150,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              for (var i = 0; i < tools.length; i++)
                ListTile(
                  dense: true,
                  visualDensity: VisualDensity.compact,
                  minLeadingWidth: 18,
                  horizontalTitleGap: 8,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  leading: Icon(tools[i].icon, size: 18),
                  title: Text(tools[i].label),
                  selected: i == _selected,
                  selectedTileColor:
                      Theme.of(context).colorScheme.primary.withOpacity(0.12),
                  onTap: () => setState(() {
                    _selected = i;
                    _opened.add(i);
                  }),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Column(
            children: [
              PanelHeader(tools[_selected].label, onClose: widget.onClose),
              Expanded(
                child: IndexedStack(
                  index: _selected,
                  sizing: StackFit.expand,
                  children: [
                    for (var i = 0; i < tools.length; i++)
                      _opened.contains(i)
                          ? Builder(builder: tools[i].builder)
                          : const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PanelHeader extends StatelessWidget {
  final String title;
  final VoidCallback onClose;
  const PanelHeader(this.title, {Key? key, required this.onClose})
      : super(key: key);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(title,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClose,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
        ],
      );
}

/// Runs a tool and shows its text. With a [warning] it first asks, and asks
/// again before every later run.
class ToolOutputView extends StatefulWidget {
  final String label;
  final String? warning;
  final Future<String> Function() run;
  const ToolOutputView(
      {Key? key, required this.label, this.warning, required this.run})
      : super(key: key);

  @override
  State<ToolOutputView> createState() => _ToolOutputViewState();
}

class _ToolOutputViewState extends State<ToolOutputView> {
  late bool _started = widget.warning == null;

  @override
  Widget build(BuildContext context) {
    if (!_started) {
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(widget.warning!),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: Colors.red.shade700,
                  foregroundColor: Colors.white),
              onPressed: () => setState(() => _started = true),
              child: Text('${widget.label} now'),
            ),
          ),
        ],
      );
    }
    return AgentDataView<String>(
      load: widget.run,
      onRefresh: widget.warning == null
          ? null
          : () => setState(() => _started = false),
      builder: (text) => SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: SelectableText(text,
            style: const TextStyle(
                fontFamily: 'Consolas',
                fontFamilyFallback: ['Menlo', 'monospace'],
                fontSize: 12)),
      ),
    );
  }
}
