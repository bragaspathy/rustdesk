// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'package:flutter/material.dart';

import 'system_info.dart';

/// Read-only commands that print base64 of `{"services":[...]}` between the
/// markers.
const Map<String, String> kServiceCommands = {
  'Windows': r'$j=@{services=@(Get-Service|ForEach-Object{'
      r'[pscustomobject][ordered]@{name=$_.DisplayName;id=$_.Name;'
      r'running=($_.Status -eq "Running");status=$_.Status.ToString()}})}'
      r'|ConvertTo-Json -Depth 3 -Compress; '
      r'"@@"+"RDSTART@@"; '
      r'[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)); '
      r'"@@"+"RDEND@@"',

  // Not tried on a Mac yet. Uses launchctl list (user-session jobs, no sudo).
  'Mac OS': r'''printf '@@%s@@\n' RDSTART; '''
      r'''launchctl list | LC_ALL=C awk '''
      r''''BEGIN{printf "{\"services\":["} NR==1&&$1=="PID"{next} '''
      r'''{run=($1~/^[0-9]+$/?"true":"false"); lbl=$3; '''
      r'''gsub(/\\/,"\\\\",lbl); gsub(/"/,"\\\"",lbl); '''
      r'''if(lbl!=""){if(n++)printf ","; '''
      r'''printf "{\"name\":\"%s\",\"running\":%s}",lbl,run}} '''
      r'''END{printf "]}"}' | base64; '''
      r'''printf '@@%s@@\n' RDEND''',
};

class ServiceInfo {
  final String name;
  final String? id, status;
  final bool running;
  const ServiceInfo(this.name, {this.id, required this.running, this.status});

  /// Null while the output has no complete data yet; throws [FormatException]
  /// when the data is damaged.
  static List<ServiceInfo>? parseList(String output) {
    final j = decodeAgentData(output);
    if (j == null) return null;
    return [
      for (final s in agentMaps(j['services']))
        if (agentText(s['name']) != null || agentText(s['id']) != null)
          ServiceInfo(
            agentText(s['name']) ?? agentText(s['id'])!,
            id: agentText(s['id']),
            running: s['running'] is bool
                ? s['running'] as bool
                : agentText(s['status'])?.toLowerCase() == 'running',
            status: agentText(s['status']),
          ),
    ];
  }
}

enum _ServiceFilter { all, running, stopped }

/// Read-only list of system services with name, running/stopped state, and search.
class ServicesTab extends StatefulWidget {
  final List<ServiceInfo> services;
  const ServicesTab({Key? key, required this.services}) : super(key: key);

  @override
  State<ServicesTab> createState() => _ServicesTabState();
}

class _ServicesTabState extends State<ServicesTab> {
  final _controller = TextEditingController();
  String _query = '';
  _ServiceFilter _filter = _ServiceFilter.all;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<ServiceInfo> get _visible {
    final list = [
      for (final s in widget.services)
        if (_matchesFilter(s) && _matchesQuery(s)) s,
    ];
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  bool _matchesFilter(ServiceInfo s) => switch (_filter) {
        _ServiceFilter.all => true,
        _ServiceFilter.running => s.running,
        _ServiceFilter.stopped => !s.running,
      };

  bool _matchesQuery(ServiceInfo s) {
    if (_query.isEmpty) return true;
    if (s.name.toLowerCase().contains(_query)) return true;
    final id = s.id;
    return id != null && id.toLowerCase().contains(_query);
  }

  @override
  Widget build(BuildContext context) {
    final services = _visible;
    final caption = Theme.of(context).textTheme.bodySmall;
    final countText = _query.isEmpty && _filter == _ServiceFilter.all
        ? '${widget.services.length} services'
        : '${services.length} of ${widget.services.length} matching';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _controller,
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Filter services',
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
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(countText, style: caption),
              for (final f in _ServiceFilter.values)
                ChoiceChip(
                  label: Text(_filterLabel(f)),
                  selected: _filter == f,
                  onSelected: (_) => setState(() => _filter = f),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: services.isEmpty
              ? Center(
                  child: Text(widget.services.isEmpty
                      ? 'No services reported.'
                      : 'No matching services.'),
                )
              : ListView.separated(
                  itemCount: services.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) =>
                      _ServiceRow(service: services[index]),
                ),
        ),
      ],
    );
  }

  static String _filterLabel(_ServiceFilter f) => switch (f) {
        _ServiceFilter.all => 'All',
        _ServiceFilter.running => 'Running',
        _ServiceFilter.stopped => 'Stopped',
      };
}

class _ServiceRow extends StatelessWidget {
  final ServiceInfo service;
  const _ServiceRow({required this.service});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final statusLabel =
        service.status ?? (service.running ? 'Running' : 'Stopped');
    final statusColor = service.running ? Colors.green : Colors.grey;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name,
                    style: const TextStyle(fontWeight: FontWeight.w500)),
                if (service.id != null && service.id != service.name)
                  Text(service.id!, style: small),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: service.running ? Colors.green.shade800 : Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
