// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/legacy.dart';

bool isTilingWindowManager() {
  if (kIsWeb || !Platform.isLinux) return false;

  final env = Platform.environment;

  // Direct socket or instance detections
  if (env.containsKey('HYPRLAND_INSTANCE_SIGNATURE') ||
      env.containsKey('SWAYSOCK') ||
      env.containsKey('I3SOCK') ||
      env.containsKey('BSPWM_SOCKET') ||
      env.containsKey('RIVER_SOCKET')) {
    return true;
  }

  // Desktop environment or session string detections
  final desktop = (env['XDG_CURRENT_DESKTOP'] ?? '').toLowerCase();
  final session = (env['DESKTOP_SESSION'] ?? '').toLowerCase();
  final sessionDesktop = (env['XDG_SESSION_DESKTOP'] ?? '').toLowerCase();

  const tilingKeywords = [
    'hyprland',
    'i3',
    'sway',
    'bspwm',
    'dwm',
    'awesome',
    'qtile',
    'xmonad',
    'river',
    'niri',
    'leftwm',
    'herbstluftwm',
    'omarchy',
  ];

  for (final keyword in tilingKeywords) {
    if (desktop.contains(keyword) ||
        session.contains(keyword) ||
        sessionDesktop.contains(keyword)) {
      return true;
    }
  }

  return false;
}

class WindowsWindowFrame extends StatelessWidget {
  final Widget child;

  const WindowsWindowFrame({
    Key? key,
    required this.child,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || (!Platform.isWindows && !Platform.isLinux)) {
      return child;
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final outerBgColor =
        isDark ? const Color(0xFF0F1115) : const Color(0xFFE8EBF0);

    return ColoredBox(
      color: outerBgColor,
      child: Column(
        children: [
          const RepaintBoundary(child: WindowsTitleBar()),
          Expanded(
            child: child,
          ),
        ],
      ),
    );
  }
}

class WindowsTitleBar extends StatefulWidget {
  const WindowsTitleBar({Key? key}) : super(key: key);

  @override
  State<WindowsTitleBar> createState() => _WindowsTitleBarState();
}

class _WindowsTitleBarState extends State<WindowsTitleBar> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _checkMaximized();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _checkMaximized() async {
    try {
      final max = await windowManager.isMaximized();
      if (mounted) {
        setState(() => _isMaximized = max);
      }
    } catch (_) {}
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  @override
  void onWindowClose() async {
    final bool shouldClose = await confirmExitIfUnsyncedChanges(
      navigatorKey.currentContext ?? context,
    );
    if (shouldClose) {
      await windowManager.destroy();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isTiling = isTilingWindowManager();

    if (isTiling) {
      return Container(
        height: 10,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: DragToMoveArea(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTap: () async {
              if (_isMaximized) {
                await windowManager.unmaximize();
              } else {
                await windowManager.maximize();
              }
            },
            child: Container(
              color: Colors.transparent,
              height: double.infinity,
            ),
          ),
        ),
      );
    }

    return Container(
      height: 32,
      padding: const EdgeInsets.only(left: 10, right: 4),
      child: Row(
        children: [
          Expanded(
            child: DragToMoveArea(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onDoubleTap: () async {
                  if (_isMaximized) {
                    await windowManager.unmaximize();
                  } else {
                    await windowManager.maximize();
                  }
                },
                child: Container(
                  color: Colors.transparent,
                  height: double.infinity,
                ),
              ),
            ),
          ),
          _WindowsCaptionButtons(isMaximized: _isMaximized),
        ],
      ),
    );
  }
}

class _WindowsCaptionButtons extends StatelessWidget {
  final bool isMaximized;

  const _WindowsCaptionButtons({
    Key? key,
    required this.isMaximized,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? Colors.white.withOpacity(0.85) : Colors.black87;
    final hoverBg = isDark
        ? Colors.white.withOpacity(0.08)
        : Colors.black.withOpacity(0.06);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WindowCaptionButton(
          icon: Icons.remove_rounded,
          iconSize: 16,
          iconColor: iconColor,
          hoverBg: hoverBg,
          onTap: () => windowManager.minimize(),
        ),
        _WindowCaptionButton(
          icon: isMaximized
              ? Icons.filter_none_rounded
              : Icons.crop_square_rounded,
          iconSize: isMaximized ? 13 : 15,
          iconColor: iconColor,
          hoverBg: hoverBg,
          onTap: () async {
            if (isMaximized) {
              await windowManager.unmaximize();
            } else {
              await windowManager.maximize();
            }
          },
        ),
        _WindowCaptionButton(
          icon: Icons.close_rounded,
          iconSize: 16,
          iconColor: iconColor,
          hoverBg: const Color(0xFFE81123),
          hoverIconColor: Colors.white,
          onTap: () => windowManager.close(),
        ),
      ],
    );
  }
}

class _WindowCaptionButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final Color hoverBg;
  final Color? hoverIconColor;
  final VoidCallback onTap;

  const _WindowCaptionButton({
    required this.icon,
    required this.iconSize,
    required this.iconColor,
    required this.hoverBg,
    this.hoverIconColor,
    required this.onTap,
  });

  @override
  State<_WindowCaptionButton> createState() => _WindowCaptionButtonState();
}

class _WindowCaptionButtonState extends State<_WindowCaptionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: 40,
          height: 28,
          decoration: BoxDecoration(
            color: _hovered ? widget.hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: _hovered
                  ? (widget.hoverIconColor ?? widget.iconColor)
                  : widget.iconColor,
            ),
          ),
        ),
      ),
    );
  }
}
