// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'package:flutter/material.dart';

import 'system_info.dart';

/// Runs [load] when first shown and on refresh. The last data stays visible
/// while a refresh runs or after it failed.
class AgentDataView<T extends Object> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(T data) builder;

  /// Replaces what the refresh button does.
  final VoidCallback? onRefresh;
  const AgentDataView(
      {Key? key, required this.load, required this.builder, this.onRefresh})
      : super(key: key);

  @override
  State<AgentDataView<T>> createState() => _AgentDataViewState<T>();
}

class _AgentDataViewState<T extends Object> extends State<AgentDataView<T>> {
  T? _data;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    T? data;
    String? error;
    try {
      data = await widget.load();
    } on FormatException {
      error = 'The PC sent damaged data. Try again.';
    } catch (e) {
      error = '$e';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _data = data ?? _data;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  error ?? (_loading ? 'Reading data from the PC...' : ''),
                  style: error == null
                      ? null
                      : TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh, size: 18),
                onPressed: _loading ? null : widget.onRefresh ?? _load,
              ),
            ],
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (data != null) Expanded(child: widget.builder(data)),
      ],
    );
  }
}

/// CPU, memory, storage and ROM of the PC. Shows only what the PC reported.
class PerformanceTab extends StatelessWidget {
  final SystemInfo info;
  const PerformanceTab({Key? key, required this.info}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final i = info;
    final load = i.cpuLoad;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _Section('CPU', percent: load, rows: {
          'Name': i.cpuName,
          'Cores': _whole(i.cores),
          'Threads': _whole(i.threads),
          'Speed': i.mhz == null
              ? null
              : '${(i.mhz! / 1000).toStringAsFixed(2)} GHz',
        }),
        _usage('Memory', i.ramTotal, i.ramFree),
        for (final d in i.disks)
          _usage(
              ['Disk', d.name, if (d.label != null) '(${d.label})'].join(' '),
              d.total,
              d.free),
        _Section('ROM (BIOS)', rows: {
          'Vendor': i.biosVendor,
          'Version': i.biosVersion,
          'Date': i.biosDate,
          'Serial number': i.serial,
        }),
        _Section('System', rows: {
          'Model': i.model,
          'OS': i.os,
          'Uptime': _uptime(i.uptimeSec),
        }),
      ],
    );
  }

  static Widget _usage(String title, num? total, num? free) {
    final used = total == null || free == null ? null : total - free;
    return _Section(title,
        percent: used == null || total == 0 ? null : used / total! * 100,
        rows: {
          'Used': _size(used),
          'Free': _size(free),
          'Total': _size(total),
        });
  }
}

class _Section extends StatelessWidget {
  final String title;
  final num? percent;
  final Map<String, String?> rows;
  const _Section(this.title, {this.percent, required this.rows});

  @override
  Widget build(BuildContext context) {
    final percent = this.percent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
              if (percent != null) Text('${percent.round()}%'),
            ],
          ),
          if (percent != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: LinearProgressIndicator(
                  value: percent / 100, minHeight: 8, semanticsLabel: title),
            ),
          for (final row in rows.entries)
            if (row.value != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 110, child: Text(row.key)),
                  Expanded(child: SelectableText(row.value!)),
                ],
              ),
        ],
      ),
    );
  }
}

String? _whole(num? n) => n?.round().toString();

String? _size(num? bytes) =>
    bytes == null ? null : '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';

String? _uptime(num? seconds) {
  if (seconds == null) return null;
  final d = Duration(seconds: seconds.round());
  return '${d.inDays} d ${d.inHours % 24} h ${d.inMinutes % 60} min';
}
