import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/app_controller.dart';
import '../core/repository.dart';
import '../shared/components.dart';

/// The floor icon of this device: a switch that starts off.
/// It is never a shared vehicle color selector.
class LauncherIconSetting extends StatefulWidget {
  const LauncherIconSetting({super.key, required this.controller});
  final AppController controller;
  @override
  State<LauncherIconSetting> createState() => _LauncherIconSettingState();
}

class _LauncherIconSettingState extends State<LauncherIconSetting> {
  bool _busy = false;
  Future<void> _toggle(bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.controller.setFloorIconEnabled(enabled);
    } on Object catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retry() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.controller.syncFloorIcon();
    if (!mounted) return;
    setState(() => _busy = false);
    showMessage(context, widget.controller.iconWarning ?? '앱 아이콘을 확인했어요.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SwitchRow(
        icon: Icons.apps_rounded,
        title: '주차 층수 앱 아이콘',
        subtitle:
            widget.controller.iconWarning ??
            (defaultTargetPlatform == TargetPlatform.iOS
                ? '켜면 층이 바뀔 때마다 iPhone이 확인 창을 띄워요.'
                : '켜면 저장한 층에 맞춰 앱 아이콘이 바뀌어요.'),
        value: widget.controller.floorIconEnabled,
        onChanged: _busy ? null : _toggle,
      ),
      if (widget.controller.iconWarning != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy ? null : _retry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('아이콘 다시 맞추기'),
            ),
          ),
        ),
    ],
  );
}
