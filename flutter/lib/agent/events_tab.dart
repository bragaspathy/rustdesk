// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'package:flutter/material.dart';

import 'system_info.dart';

/// Read-only commands that print base64 of `{"events":[...],"denied":[...]}`
/// between the markers.
const Map<String, String> kEventLogCommands = {
  'Windows': r'$denied=@(); $ev=@(); '
      r'foreach($l in @("System","Application")){'
      r'try{$ev+=Get-WinEvent -FilterHashtable @{LogName=$l;Level=@(1,2)} '
      r'-MaxEvents 50 -ErrorAction Stop}'
      r'catch{if($_.FullyQualifiedErrorId -notlike "NoMatchingEventsFound*"){'
      r'$denied+=$l}}}; '
      r'$items=@($ev|Sort-Object TimeCreated -Descending|'
      r'Select-Object -First 50|ForEach-Object{'
      r'$m="$($_.Message)".Trim(); '
      r'if($m.Length -gt 500){$m=$m.Substring(0,500)+"..."}; '
      r'[pscustomobject][ordered]@{'
      r'time=$_.TimeCreated.ToString("yyyy-MM-dd HH:mm:ss");'
      r'log=$_.LogName;source=$_.ProviderName;message=$m}}); '
      r'$j=@{events=$items;denied=@($denied)}|ConvertTo-Json -Depth 3 -Compress; '
      r'"@@"+"RDSTART@@"; '
      r'[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)); '
      r'"@@"+"RDEND@@"',

  // Not tried on a Mac yet. Uses macOS unified log (last 2 hours, no sudo).
  'Mac OS': r'''printf '@@%s@@\n' RDSTART; '''
      r'''{ log show --predicate 'messageType == error' --style ndjson '''
      r'''--last 2h 2>/dev/null | tail -n 50 | LC_ALL=C awk '''
      r''''BEGIN{printf "{\"events\":["} /^\{/{if(n++)printf ","; '''
      r'''printf "%s",$0} END{printf "]}"}' || '''
      r'''printf '{"events":[],"denied":["Unified Log"]}'; } | base64; '''
      r'''printf '@@%s@@\n' RDEND''',
};

class EventLogEntry {
  final String? time, log, source, message;
  const EventLogEntry({this.time, this.log, this.source, this.message});

  factory EventLogEntry._fromMap(Map m) {
    final proc = agentText(m['processImagePath']);
    final procName = proc?.split('/').last;
    return EventLogEntry(
      time: agentText(m['time']) ?? _shortTimestamp(agentText(m['timestamp'])),
      log: agentText(m['log']),
      source: agentText(m['source']) ?? agentText(m['subsystem']) ?? procName,
      message: agentText(m['message']) ?? agentText(m['eventMessage']),
    );
  }

  static String? _shortTimestamp(String? ts) {
    if (ts == null) return null;
    // Trim fractional seconds / timezone from macOS log timestamps when long.
    return ts.length > 19 ? ts.substring(0, 19) : ts;
  }
}

class EventLogData {
  final List<EventLogEntry> events;
  final List<String> deniedLogs;
  const EventLogData({required this.events, this.deniedLogs = const []});

  /// Null while the output has no complete data yet; throws [FormatException]
  /// when the data is damaged.
  static EventLogData? parse(String output) {
    final j = decodeAgentData(output);
    if (j == null) return null;
    final rawDenied = j['denied'];
    final denied = [
      for (final d in rawDenied is List ? rawDenied : [rawDenied])
        if (agentText(d) != null) agentText(d)!,
    ];
    final events = [
      for (final e in agentMaps(j['events'])) EventLogEntry._fromMap(e),
    ];
    return EventLogData(events: events, deniedLogs: denied);
  }
}

/// Read-only list of recent System/Application event log errors with search.
class EventsTab extends StatefulWidget {
  final EventLogData data;
  const EventsTab({Key? key, required this.data}) : super(key: key);

  @override
  State<EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<EventsTab> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<EventLogEntry> get _visible {
    if (_query.isEmpty) return widget.data.events;
    return [
      for (final e in widget.data.events)
        if (_matches(e, _query)) e,
    ];
  }

  static bool _matches(EventLogEntry e, String q) {
    for (final v in [e.source, e.message, e.log, e.time]) {
      if (v != null && v.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final events = _visible;
    final denied = widget.data.deniedLogs;
    final caption = Theme.of(context).textTheme.bodySmall;
    final countText = _query.isEmpty
        ? '${widget.data.events.length} recent errors'
        : '${events.length} of ${widget.data.events.length} matching';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _controller,
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Filter event errors',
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
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Text(countText, style: caption),
        ),
        if (denied.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Text(
              'Could not read ${denied.join(", ")} log(s); '
              'the session user may lack permission.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: events.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      widget.data.events.isEmpty
                          ? (denied.isNotEmpty
                              ? 'The session user may not read this log.'
                              : 'No recent error events.')
                          : 'No matching events.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: events.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) => _EventRow(entry: events[index]),
                ),
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  final EventLogEntry entry;
  const _EventRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final small = Theme.of(context).textTheme.bodySmall;
    final meta = [
      if (entry.log != null) entry.log!,
      if (entry.time != null) entry.time!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            entry.source ?? '(Unknown source)',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (meta.isNotEmpty) Text(meta, style: small),
          if (entry.message != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(entry.message!),
            ),
        ],
      ),
    );
  }
}
