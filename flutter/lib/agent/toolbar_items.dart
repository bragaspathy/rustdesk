part of 'package:flutter_hbb/desktop/widgets/remote_toolbar.dart';

// Opens and closes the docked tools side panel (lib/agent/side_panel.dart).
class _ToolsButton extends StatelessWidget {
  final FFI ffi;
  const _ToolsButton({Key? key, required this.ffi}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!kToolCommands.containsKey(ffi.ffiModel.pi.platform)) return Offstage();
    return _IconMenuButton(
      tooltip: 'Tools',
      // Fills the button like the SVG icons do, or the background shrinks.
      icon: const SizedBox.square(
        dimension: _ToolbarTheme.buttonSize,
        child: Icon(Icons.build, size: 18, color: Colors.white),
      ),
      color: _ToolbarTheme.blueColor,
      hoverColor: _ToolbarTheme.hoverBlueColor,
      onPressed: ffi.canvasModel.toolsOpen.toggle,
    );
  }
}

// Elapsed time since this session window opened.
class _SessionTimer extends StatefulWidget {
  const _SessionTimer({Key? key}) : super(key: key);
  @override
  State<_SessionTimer> createState() => _SessionTimerState();
}

class _SessionTimerState extends State<_SessionTimer> {
  final _start = DateTime.now();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now().difference(_start);
    String two(int n) => n.toString().padLeft(2, '0');
    final text = d.inHours > 0
        ? '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}'
        : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
    return Tooltip(
      message: 'Session duration',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Center(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]))),
      ),
    );
  }
}
