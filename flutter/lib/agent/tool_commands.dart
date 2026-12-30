// Keep this file free of imports that lead to generated_bridge.dart, so its
// tests can run without the native Rust bridge build.
import 'dart:convert';

import 'system_info.dart';

/// Finds the RustDesk client on Windows and leaves it in `$c`: Svc, Status,
/// Start, Exe. The service comes first; a client can also run from a folder
/// without one. The folder check keeps unrelated programs out.
const kWindowsFindClient = r'$c=@(Get-CimInstance Win32_Service|'
    r'Where-Object{$_.PathName -match "--service" -and '
    r'"$($_.Name) $($_.DisplayName)" -match "rustdesk"}|'
    r'ForEach-Object{[pscustomobject]@{Svc=$_.Name; Status=$_.State; '
    r'''Start=$_.StartMode; Exe=$_.PathName -replace '^\s*"?(.+?\.exe).*$','$1'}}); '''
    r'$c+=@(Get-CimInstance Win32_Process|'
    r'Where-Object{$_.Name -match "^(?!RuntimeBroker).*rustdesk" -and '
    r'$_.ExecutablePath -and (Test-Path -LiteralPath '
    r'(Join-Path (Split-Path $_.ExecutablePath) librustdesk.dll))}|'
    r'ForEach-Object{[pscustomobject]@{Svc=$null; '
    r'Status="Running without a Windows service"; Start=$null; '
    r'Exe=$_.ExecutablePath}}); '
    r'$c=$c|Sort-Object {-not $_.Svc}|Select-Object -First 1; '
    r'if(!$c){"No RustDesk client was found on this PC."; '
    r'return}; ';

const _windowsNeedsServiceAndAdmin =
    r'if(!$c.Svc){"$($c.Exe) runs without a Windows service, so this is not possible."; '
    r'return}; '
    r'if(!([Security.Principal.WindowsPrincipal]'
    r'[Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole("Administrators"))'
    r'{"This needs administrator rights on the remote PC."; return}; ';

// The text goes out first; the hidden helper acts 5 seconds later, when the
// data has arrived. It gets the names as variables, never as command text.
String _windowsLater(String action, String message) =>
    r'$env:AGENT_SVC=$c.Svc; $env:AGENT_EXE=$c.Exe; '
    r'Start-Process powershell -WindowStyle Hidden -ArgumentList '
    "'-NoProfile -Command \"Start-Sleep 5; $action\"'; "
    '"$message"';

String _windows(String body) =>
    '\$j=@{text=(&{$body} 2>&1|Out-String -Width 160)}|ConvertTo-Json -Compress; '
    r'"@@"+"RDSTART@@"; '
    r'[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($j)); '
    r'"@@"+"RDEND@@"';

// Sets f (plist), b (com.carriez.<name>) and a (the app). Not tried on a Mac.
const _macFindClient = r'd=/Library/LaunchDaemons; '
    r'''f=$(ls $d | grep -i 'rustdesk.*_service\.plist$' | head -n 1); '''
    r'b=${f%_service.plist}; a="/Applications/${b##*.}.app"; ';

// A hidden terminal cannot ask for the sudo password.
String _macRoot(String body) => '${_macFindClient}if [ -z "\$f" ]; then '
    'echo "No RustDesk client was found."; '
    'elif ! sudo -n true; then echo "This needs the Mac password."; '
    'else $body; fi';

String _mac(String body) => r'''printf '@@%s@@\n' RDSTART; '''
    r'''{ printf '{"b64":"'; '''
    '{ $body; } 2>&1 | base64 | '
    r'''tr -d '\n'; printf '"}'; } | base64; printf '@@%s@@\n' RDEND''';

/// Fixed commands of the tools window by peer platform and tool name. They
/// print their text like [kSystemInfoCommands] print their data.
final Map<String, Map<String, String>> kToolCommands = {
  'Windows': {
    'Service status': _windows('$kWindowsFindClient'
        r'[pscustomobject][ordered]@{'
        r'Client=(Split-Path $c.Exe -Leaf); Folder=(Split-Path $c.Exe); '
        r'Version=(Get-Item -LiteralPath $c.Exe).VersionInfo.ProductVersion; '
        r'Service=$c.Svc; Status=$c.Status; "Start type"=$c.Start; '
        r'"Signed-in user"=(Get-CimInstance Win32_ComputerSystem).UserName}|'
        r'Format-List'),
    'Network check': _windows(
        'ipconfig /all; ping.exe -n 2 8.8.8.8; Resolve-DnsName google.com'),
    'Flush DNS': _windows('ipconfig /flushdns'),
    'Restart service': _windows(kWindowsFindClient +
        _windowsNeedsServiceAndAdmin +
        _windowsLater(r'Restart-Service $env:AGENT_SVC -Force',
            r'The service $($c.Svc) restarts in 5 seconds.')),
    'Reboot': _windows(
        'shutdown.exe /r /t 10 /c "Restart requested by support"; '
        r'if($LASTEXITCODE -eq 0){"The PC restarts in 10 seconds."}'),
    'Uninstall': _windows(kWindowsFindClient +
        _windowsNeedsServiceAndAdmin +
        _windowsLater(
            r'Stop-Service $env:AGENT_SVC -Force; & $env:AGENT_EXE --uninstall',
            r'$($c.Svc) is removed in 5 seconds.')),
  },
  'Mac OS': {
    'Service status': _mac('$_macFindClient'
        r'echo "Client: $a"; echo "Service: ${f%.plist}"; '
        r'defaults read "$a/Contents/Info" CFBundleShortVersionString; '
        r'launchctl print "system/${f%.plist}" | grep -E "state|pid"'),
    'Network check': _mac(
        r"ifconfig | grep -E '^[a-z]|inet '; netstat -rn | head -n 8; "
        r'ping -c 2 8.8.8.8; nslookup google.com'),
    'Flush DNS': _mac(
        'sudo -n dscacheutil -flushcache && sudo -n killall -HUP mDNSResponder '
        '&& echo "DNS cache cleared."'),
    'Restart service': _mac(_macRoot(
        r'''sudo -n nohup sh -c 'sleep 5; launchctl kickstart -k "system/$1"' '''
        r'sh "${f%.plist}" >/dev/null 2>&1 & echo "Restarts in 5 seconds."')),
    'Reboot': _mac('sudo -n shutdown -r +1'),
    'Uninstall': _mac(_macRoot(
        r'''sudo -n nohup sh -c 'sleep 5; for p in /Library/LaunchDaemons/"$1"_*.plist '''
        r'''/Library/LaunchAgents/"$1"_*.plist; do launchctl bootout system "$p"; '''
        r'''rm -f "$p"; done; pkill -f "$2"; rm -rf "$2"' sh "$b" "$a" '''
        r'>/dev/null 2>&1 & echo "Removed in 5 seconds."')),
  },
};

/// Tools that run only after a second click, with what that click does.
const kToolWarnings = {
  'Restart service':
      'Restarts the remote client. This session ends; connect again after a minute.',
  'Reboot': 'Restarts the remote PC. This session ends and open work can be lost.',
  'Uninstall':
      'Removes the client from the remote PC. You cannot connect to it again.',
};

/// The text a tool printed; null while the output is not complete.
String? parseToolOutput(String output) {
  final j = decodeAgentData(output);
  if (j == null) return null;
  final b64 = j['b64'];
  final text = b64 is String
      ? utf8.decode(base64.decode(b64), allowMalformed: true)
      : j['text'];
  return agentText(text) ?? 'Done. The PC sent no text.';
}
