// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'package:flutter/material.dart';

import 'system_info.dart';

/// Searchable list of installed applications reported by the PC.
class ApplicationsTab extends StatefulWidget {
  final List<AppInfo> apps;
  const ApplicationsTab({Key? key, required this.apps}) : super(key: key);

  @override
  State<ApplicationsTab> createState() => _ApplicationsTabState();
}

class _ApplicationsTabState extends State<ApplicationsTab> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<AppInfo> get _filtered {
    if (_query.isEmpty) return widget.apps;
    return [
      for (final app in widget.apps)
        if (_matches(app, _query)) app,
    ];
  }

  static bool _matches(AppInfo app, String query) {
    if (app.name.toLowerCase().contains(query)) return true;
    final publisher = app.publisher;
    if (publisher != null && publisher.toLowerCase().contains(query)) {
      return true;
    }
    final version = app.version;
    return version != null && version.toLowerCase().contains(query);
  }

  void _setQuery(String value) {
    setState(() => _query = value.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final apps = _filtered;
    final captionStyle = Theme.of(context).textTheme.bodySmall;
    final countText = _query.isEmpty
        ? '${widget.apps.length} installed'
        : '${apps.length} of ${widget.apps.length} matching';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _controller,
            onChanged: _setQuery,
            decoration: InputDecoration(
              hintText: 'Search applications',
              isDense: true,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _controller.clear();
                        _setQuery('');
                      },
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Text(countText, style: captionStyle),
        ),
        const Divider(height: 1),
        Expanded(
          child: apps.isEmpty
              ? Center(
                  child: Text(widget.apps.isEmpty
                      ? 'No applications reported.'
                      : 'No matching applications.'),
                )
              : ListView.separated(
                  itemCount: apps.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) => _AppRow(app: apps[index]),
                ),
        ),
      ],
    );
  }
}

class _AppRow extends StatelessWidget {
  final AppInfo app;
  const _AppRow({required this.app});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  app.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (app.version != null) ...[
                const SizedBox(width: 8),
                Text(app.version!, style: small),
              ],
            ],
          ),
          if (app.publisher != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(app.publisher!, style: small),
            ),
        ],
      ),
    );
  }
}
