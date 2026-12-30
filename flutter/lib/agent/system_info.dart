// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'dart:convert';

/// Printed around the data. The commands below build them from pieces, so the
/// shell's echo of the typed command never matches.
const kDataStart = '@@RDSTART@@';
const kDataEnd = '@@RDEND@@';

/// Read-only commands that print base64 of UTF-8 JSON between the markers.
/// Base64, because a terminal wraps lines and can drop spaces and accents.
/// Keys: the peer platform names (kPeerPlatformWindows, kPeerPlatformMacOS).
const Map<String, String> kSystemInfoCommands = {
  // Works in Windows PowerShell 5.1 and PowerShell 7. Sizes are in bytes.
  'Windows': r'$c=@(Get-CimInstance Win32_Processor); '
      r'$o=Get-CimInstance Win32_OperatingSystem; '
      r'$s=Get-CimInstance Win32_ComputerSystem; '
      r'$b=Get-CimInstance Win32_BIOS; '
      r'$j=[ordered]@{'
      r'os="$($o.Caption) $($o.Version)"; '
      r'uptimeSec=[long]((Get-Date)-$o.LastBootUpTime).TotalSeconds; '
      r'model="$($s.Manufacturer) $($s.Model)"; '
      r'cpu=[ordered]@{name="$($c[0].Name)".Trim(); '
      r'cores=($c|Measure-Object NumberOfCores -Sum).Sum; '
      r'threads=($c|Measure-Object NumberOfLogicalProcessors -Sum).Sum; '
      r'mhz=$c[0].MaxClockSpeed; '
      r'load=($c|Measure-Object LoadPercentage -Average).Average}; '
      r'ram=[ordered]@{total=[long]$o.TotalVisibleMemorySize*1024; '
      r'free=[long]$o.FreePhysicalMemory*1024}; '
      r'bios=[ordered]@{vendor=$b.Manufacturer; version=$b.SMBIOSBIOSVersion; '
      r'date=$(if($b.ReleaseDate){$b.ReleaseDate.ToString("yyyy-MM-dd")}); '
      r'serial=$b.SerialNumber}; '
      r'disks=@(Get-CimInstance Win32_LogicalDisk -Filter DriveType=3|'
      r'ForEach-Object{[ordered]@{name=$_.DeviceID; label=$_.VolumeName; '
      r'total=$_.Size; free=$_.FreeSpace}}); '
      // The registry, not Win32_Product: that one can start MSI repairs. Both
      // views by name, or a 32-bit PowerShell misses the 64-bit applications.
      r'apps=@(@("LocalMachine","Registry64"),@("LocalMachine","Registry32"),'
      r'@("CurrentUser","Default")|ForEach-Object{'
      r'$k=[Microsoft.Win32.RegistryKey]::OpenBaseKey($_[0],$_[1]).OpenSubKey('
      r'"Software\Microsoft\Windows\CurrentVersion\Uninstall"); '
      r'if($k){$k.GetSubKeyNames()|ForEach-Object{$k.OpenSubKey($_)}}}|'
      r'Where-Object{$_ -and $_.GetValue("DisplayName") -and '
      r'$_.GetValue("SystemComponent") -ne 1}|'
      r'ForEach-Object{[pscustomobject][ordered]@{'
      r'name=$_.GetValue("DisplayName"); '
      r'version=$_.GetValue("DisplayVersion"); '
      r'publisher=$_.GetValue("Publisher")}}|'
      r'Sort-Object name,version -Unique)'
      r'}|ConvertTo-Json -Depth 4 -Compress; '
      r'"@@"+"RDSTART@@"; '
      r'[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)); '
      r'"@@"+"RDEND@@"',

  // Not tried on a Mac yet. Other JSON shape than Windows: `sp` is the output
  // of system_profiler, `cpu` and `mem` are text lines. Listing the
  // applications can take a minute. Keep it under 1024 bytes: a macOS terminal
  // cuts longer lines that arrive before the shell prompt.
  'Mac OS': r'''printf '@@%s@@\n' RDSTART; '''
      r'''{ printf '{"os":"%s","cpu":"%s","mem":"%s","sp":' '''
      r'''"macOS $(sw_vers -productVersion)" '''
      r'''"$(top -l 2 -n 0 | grep 'CPU usage' | tail -n 1)" '''
      r'''"$(memory_pressure | tail -n 1)"; '''
      r'''system_profiler -json SPHardwareDataType SPStorageDataType '''
      r'''SPApplicationsDataType 2>/dev/null; printf '}'; } | base64; '''
      r'''printf '@@%s@@\n' RDEND''',
};

/// What the side panel shows. Anything the PC did not report is null or empty.
/// Sizes are in bytes, loads in percent.
class SystemInfo {
  final String? os, model, cpuName, biosVendor, biosVersion, biosDate, serial;
  final num? uptimeSec, cores, threads, mhz, cpuLoad, ramTotal, ramFree;
  final List<DiskInfo> disks;
  final List<AppInfo> apps;

  SystemInfo._windows(Map j)
      : os = agentText(j['os']),
        model = agentText(j['model']),
        uptimeSec = agentNum(j['uptimeSec']),
        cpuName = agentText(_map(j['cpu'])['name']),
        cores = agentNum(_map(j['cpu'])['cores']),
        threads = agentNum(_map(j['cpu'])['threads']),
        mhz = agentNum(_map(j['cpu'])['mhz']),
        cpuLoad = agentNum(_map(j['cpu'])['load']),
        ramTotal = agentNum(_map(j['ram'])['total']),
        ramFree = agentNum(_map(j['ram'])['free']),
        biosVendor = agentText(_map(j['bios'])['vendor']),
        biosVersion = agentText(_map(j['bios'])['version']),
        biosDate = agentText(_map(j['bios'])['date']),
        serial = agentText(_map(j['bios'])['serial']),
        disks = [
          for (final d in agentMaps(j['disks']))
            DiskInfo(agentText(d['name']) ?? '', agentText(d['label']),
                agentNum(d['total']), agentNum(d['free']))
        ],
        apps = [
          for (final a in agentMaps(j['apps']))
            AppInfo(agentText(a['name']) ?? '', agentText(a['version']),
                agentText(a['publisher']))
        ];

  // Field names of system_profiler, not checked against a real Mac yet.
  factory SystemInfo._mac(Map j) {
    final sp = _map(j['sp']);
    final hw = agentMaps(sp['SPHardwareDataType']).firstOrNull ?? const {};
    final gb = _numberIn(hw['physical_memory'], r'([\d.]+) *GB');
    final ram = gb == null ? null : gb * 1024 * 1024 * 1024;
    final freePercent = _numberIn(j['mem'], r'([\d.]+)%');
    final idle = _numberIn(j['cpu'], r'([\d.]+)% *idle');
    return SystemInfo._(
      os: agentText(j['os']),
      model: agentText(hw['machine_name']) ?? agentText(hw['machine_model']),
      cpuName: agentText(hw['chip_type']) ?? agentText(hw['cpu_type']),
      // "proc 8:4:4" on Apple chips, a plain number on Intel.
      cores: _numberIn(hw['number_processors'], r'(\d+)'),
      cpuLoad: idle == null ? null : 100 - idle,
      ramTotal: ram,
      ramFree:
          ram == null || freePercent == null ? null : ram * freePercent / 100,
      biosVersion: agentText(hw['boot_rom_version']),
      serial: agentText(hw['serial_number']),
      disks: [
        for (final d in agentMaps(sp['SPStorageDataType']))
          // Helper volumes that share the space of the main one.
          if (!'${d['mount_point']}'.startsWith('/System/Volumes/'))
            DiskInfo(agentText(d['mount_point']) ?? '', agentText(d['_name']),
                agentNum(d['size_in_bytes']), agentNum(d['free_space_in_bytes']))
      ],
      apps: [
        for (final a in agentMaps(sp['SPApplicationsDataType']))
          AppInfo(agentText(a['_name']) ?? '', agentText(a['version']), null)
      ],
    );
  }

  SystemInfo._({
    this.os,
    this.model,
    this.cpuName,
    this.cores,
    this.cpuLoad,
    this.ramTotal,
    this.ramFree,
    this.biosVersion,
    this.serial,
    required this.disks,
    required this.apps,
  })  : uptimeSec = null,
        threads = null,
        mhz = null,
        biosVendor = null,
        biosDate = null;

  /// Null while the output has no complete data yet; throws [FormatException]
  /// when the data is damaged.
  static SystemInfo? parse(String output) {
    final j = decodeAgentData(output);
    if (j == null) return null;
    return j.containsKey('sp') ? SystemInfo._mac(j) : SystemInfo._windows(j);
  }
}

class DiskInfo {
  final String name;
  final String? label;
  final num? total, free;
  DiskInfo(this.name, this.label, this.total, this.free);
}

class AppInfo {
  final String name;
  final String? version, publisher;
  AppInfo(this.name, this.version, this.publisher);
}

// Window titles (OSC), then colours and cursor moves (CSI), then short ones.
final _escapes = RegExp('\x1b\\][^\x07\x1b]*(?:\x07|\x1b\\\\)'
    '|\x1b\\[[0-?]*[ -/]*[@-~]'
    '|\x1b[ -/]*[0-~]');
final _blanks = RegExp('[\x00-\x20\x7f]');

/// The JSON object of the last complete run in raw terminal output. Null when
/// there is none yet; throws [FormatException] when it is damaged.
Map? decodeAgentData(String output) {
  final text = output.replaceAll(_escapes, '').replaceAll(_blanks, '');
  final end = text.lastIndexOf(kDataEnd);
  if (end < 0) return null;
  final start = text.lastIndexOf(kDataStart, end);
  if (start < 0) return null;
  final bytes = base64.decode(text.substring(start + kDataStart.length, end));
  final json = jsonDecode(utf8.decode(bytes, allowMalformed: true));
  if (json is! Map) throw const FormatException('Not a JSON object');
  return json;
}

String? agentText(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

num? agentNum(Object? v) => v is num ? v : null;
Map _map(Object? v) => v is Map ? v : const {};
Iterable<Map> agentMaps(Object? v) => v is List ? v.whereType<Map>() : const [];
num? _numberIn(Object? v, String pattern) =>
    num.tryParse(RegExp(pattern).firstMatch('$v')?.group(1) ?? '');
