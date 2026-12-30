// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'package:flutter/material.dart';

import 'system_info.dart';

/// Read-only commands that print base64 of `{"procs":[...]}` between the markers.
const Map<String, String> kProcessCommands = {
  // Samples Get-Process twice ~500 ms apart for CPU % without WMI/perf counters
  // that can fail on restricted sessions. CPU is null for protected processes.
  'Windows': r'$n=[Environment]::ProcessorCount; '
      r'$t=[DateTime]::UtcNow; '
      r'$a=@{}; Get-Process|ForEach-Object{'
      r'if($null -ne $_.CPU){$a[$_.Id]=$_.CPU}}; '
      r'Start-Sleep -Milliseconds 500; '
      r'$dt=([DateTime]::UtcNow-$t).TotalSeconds; '
      r'$j=@{procs=@(Get-Process|ForEach-Object{'
      r'$c=$null; '
      r'if($null -ne $_.CPU -and $a.ContainsKey($_.Id) -and $dt -gt 0){'
      r'$d=($_.CPU-$a[$_.Id])/$dt/$n*100; '
      r'if($d -ge 0){$c=[math]::Round($d,1)}}; '
      r'[pscustomobject][ordered]@{name=$_.ProcessName;pid=$_.Id;'
      r'cpu=$c;mem=$_.WorkingSet64}})}|ConvertTo-Json -Depth 3 -Compress; '
      r'"@@"+"RDSTART@@"; '
      r'[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)); '
      r'"@@"+"RDEND@@"',

  // Not tried on a Mac yet. Kept under 1024 bytes for macOS terminal input.
  'Mac OS': r'''printf '@@%s@@\n' RDSTART; '''
      r'''LC_ALL=C ps -axo pid=,pcpu=,rss=,comm= | LC_ALL=C awk '''
      r''''BEGIN{printf "{\"procs\":["} '''
      r'''{pid=$1+0; cpu=$2+0; mem=$3*1024; '''
      r'''sub(/^[ \t]*[^ \t]+[ \t]+[^ \t]+[ \t]+[^ \t]+[ \t]+/,""); '''
      r'''sub(/.*\//,""); gsub(/\\/,"\\\\"); gsub(/"/,"\\\""); '''
      r'''gsub(/[\r\n\t]/," "); '''
      r'''if($0!=""){if(n++)printf ","; '''
      r'''printf "{\"name\":\"%s\",\"pid\":%d,\"cpu\":%.1f,\"mem\":%.0f}",'''
      r'''$0,pid,cpu,mem}} END{printf "]}"}' | base64; '''
      r'''printf '@@%s@@\n' RDEND''',
};

class ProcessInfo {
  final String name;
  final num? pid, cpu, mem;
  const ProcessInfo(this.name, {this.pid, this.cpu, this.mem});

  /// Null while the output has no complete data yet; throws [FormatException]
  /// when the data is damaged.
  static List<ProcessInfo>? parseList(String output) {
    final j = decodeAgentData(output);
    if (j == null) return null;
    return [
      for (final p in agentMaps(j['procs']))
        if (agentText(p['name']) != null)
          ProcessInfo(
            agentText(p['name'])!,
            pid: agentNum(p['pid']),
            cpu: agentNum(p['cpu']),
            mem: agentNum(p['mem']),
          ),
    ];
  }
}

enum _ProcessSort { name, cpu, mem }

/// Read-only list of running processes with name, CPU %, memory, and filter.
class ProcessesTab extends StatefulWidget {
  final List<ProcessInfo> processes;
  const ProcessesTab({Key? key, required this.processes}) : super(key: key);

  @override
  State<ProcessesTab> createState() => _ProcessesTabState();
}

class _ProcessesTabState extends State<ProcessesTab> {
  final _controller = TextEditingController();
  String _query = '';
  _ProcessSort _sortBy = _ProcessSort.cpu;
  bool _descending = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setSort(_ProcessSort column) {
    setState(() {
      if (_sortBy == column) {
        _descending = !_descending;
      } else {
        _sortBy = column;
        _descending = column != _ProcessSort.name;
      }
    });
  }

  List<ProcessInfo> get _visible {
    final list = _query.isEmpty
        ? List<ProcessInfo>.from(widget.processes)
        : [
            for (final p in widget.processes)
              if (p.name.toLowerCase().contains(_query)) p,
          ];
    list.sort((a, b) {
      final cmp = switch (_sortBy) {
        _ProcessSort.name =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        _ProcessSort.cpu => (a.cpu ?? -1).compareTo(b.cpu ?? -1),
        _ProcessSort.mem => (a.mem ?? -1).compareTo(b.mem ?? -1),
      };
      if (cmp != 0) return _descending ? -cmp : cmp;
      return (b.mem ?? -1).compareTo(a.mem ?? -1);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final procs = _visible;
    final caption = Theme.of(context).textTheme.bodySmall;
    final countText = _query.isEmpty
        ? '${widget.processes.length} processes'
        : '${procs.length} of ${widget.processes.length} matching';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _controller,
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Filter processes',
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
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Text(countText, style: caption),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: _SortHeader(
                  label: 'Name',
                  active: _sortBy == _ProcessSort.name,
                  descending: _descending,
                  onTap: () => _setSort(_ProcessSort.name),
                ),
              ),
              SizedBox(
                width: 60,
                child: _SortHeader(
                  label: 'CPU',
                  alignRight: true,
                  active: _sortBy == _ProcessSort.cpu,
                  descending: _descending,
                  onTap: () => _setSort(_ProcessSort.cpu),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: _SortHeader(
                  label: 'Memory',
                  alignRight: true,
                  active: _sortBy == _ProcessSort.mem,
                  descending: _descending,
                  onTap: () => _setSort(_ProcessSort.mem),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: procs.isEmpty
              ? Center(
                  child: Text(widget.processes.isEmpty
                      ? 'No processes reported.'
                      : 'No matching processes.'),
                )
              : ListView.separated(
                  itemCount: procs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, index) => _ProcessRow(process: procs[index]),
                ),
        ),
      ],
    );
  }
}

class _SortHeader extends StatelessWidget {
  final String label;
  final bool active, descending, alignRight;
  final VoidCallback onTap;
  const _SortHeader({
    required this.label,
    required this.active,
    required this.descending,
    required this.onTap,
    this.alignRight = false,
  });

  @override
  Widget build(BuildContext context) {
    final arrow = active ? (descending ? ' v' : ' ^') : '';
    return InkWell(
      onTap: onTap,
      child: Text(
        '$label$arrow',
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          fontWeight: active ? FontWeight.bold : FontWeight.w500,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ProcessRow extends StatelessWidget {
  final ProcessInfo process;
  const _ProcessRow({required this.process});

  @override
  Widget build(BuildContext context) {
    final cpu = process.cpu;
    final cpuText = cpu == null ? '-' : '${cpu.toStringAsFixed(1)}%';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(process.name, overflow: TextOverflow.ellipsis),
          ),
          SizedBox(
            width: 60,
            child: Text(cpuText, textAlign: TextAlign.right),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            child: Text(_formatMemory(process.mem), textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

String _formatMemory(num? bytes) {
  if (bytes == null) return '-';
  if (bytes >= 1 << 30) return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
  return '${(bytes / (1 << 20)).round()} MB';
}
