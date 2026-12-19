import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../models/app_mode.dart';

abstract class TrayService {
  Future<void> initialize({
    required bool startMinimized,
    required bool minimizeToTrayOnClose,
    required Future<void> Function() onToggleConnection,
    required Future<void> Function(ClientEdition edition) onSwitchEdition,
    required Future<void> Function() onExitRequested,
  });

  Future<void> updateSnapshot(ConnectionSnapshot snapshot);

  Future<void> updateMinimizeToTray(bool minimizeToTray);

  Future<void> showWindow();

  Future<void> hideToTray();

  Future<void> dispose();
}

class NoopTrayService implements TrayService {
  ConnectionSnapshot? lastSnapshot;
  bool? lastMinimizeToTray;

  @override
  Future<void> initialize({
    required bool startMinimized,
    required bool minimizeToTrayOnClose,
    required Future<void> Function() onToggleConnection,
    required Future<void> Function(ClientEdition edition) onSwitchEdition,
    required Future<void> Function() onExitRequested,
  }) async {
    lastMinimizeToTray = minimizeToTrayOnClose;
  }

  @override
  Future<void> updateSnapshot(ConnectionSnapshot snapshot) async {
    lastSnapshot = snapshot;
  }

  @override
  Future<void> updateMinimizeToTray(bool minimizeToTray) async {
    lastMinimizeToTray = minimizeToTray;
  }

  @override
  Future<void> showWindow() async {}

  @override
  Future<void> hideToTray() async {}

  @override
  Future<void> dispose() async {}
}

class DesktopTrayService extends TrayService with TrayListener, WindowListener {
  DesktopTrayService();

  String get _iconExt =>
      defaultTargetPlatform == TargetPlatform.windows ? 'ico' : 'png';

  String get _idleIcon => 'assets/icons/tray_idle.$_iconExt';
  String get _communityIcon => 'assets/icons/tray_community.$_iconExt';
  String get _proIcon => 'assets/icons/tray_pro.$_iconExt';
  String get _terracottaIcon => 'assets/icons/tray_terracotta.$_iconExt';

  bool _initialized = false;
  bool _quitting = false;
  bool _minimizeToTrayOnClose = true;
  String? _currentIconPath;
  ConnectionSnapshot _snapshot = ConnectionSnapshot.disconnected(
    ClientEdition.community,
  );

  Future<void> Function()? _onToggleConnection;
  Future<void> Function(ClientEdition edition)? _onSwitchEdition;
  Future<void> Function()? _onExitRequested;

  bool get _isDesktop {
    return !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);
  }

  @override
  Future<void> initialize({
    required bool startMinimized,
    required bool minimizeToTrayOnClose,
    required Future<void> Function() onToggleConnection,
    required Future<void> Function(ClientEdition edition) onSwitchEdition,
    required Future<void> Function() onExitRequested,
  }) async {
    if (_initialized || !_isDesktop) return;

    _minimizeToTrayOnClose = minimizeToTrayOnClose;
    _onToggleConnection = onToggleConnection;
    _onSwitchEdition = onSwitchEdition;
    _onExitRequested = onExitRequested;

    await windowManager.ensureInitialized();

    const windowOptions = WindowOptions(
      size: Size(450, 700),
      minimumSize: Size(420, 600),
      center: true,
      title: 'ET-ProComClient',
      titleBarStyle: TitleBarStyle.normal,
    );

    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.setPreventClose(_minimizeToTrayOnClose);
      if (startMinimized) {
        await windowManager.hide();
      } else {
        await windowManager.show();
        await windowManager.focus();
      }
    });

    trayManager.addListener(this);
    windowManager.addListener(this);

    await _applyIcon(_idleIcon);
    await _applyTooltip('ET-ProComClient - 未连接');
    await _rebuildMenu();

    _initialized = true;
  }

  @override
  Future<void> updateSnapshot(ConnectionSnapshot snapshot) async {
    _snapshot = snapshot;
    if (!_initialized || !_isDesktop) return;

    final iconPath = _iconForSnapshot(snapshot);
    await _applyIcon(iconPath);
    await _applyTooltip(_tooltipForSnapshot(snapshot));
    await _rebuildMenu();
  }

  @override
  Future<void> updateMinimizeToTray(bool minimizeToTray) async {
    _minimizeToTrayOnClose = minimizeToTray;
    if (!_initialized || !_isDesktop) return;
    await windowManager.setPreventClose(minimizeToTray);
  }

  @override
  Future<void> showWindow() async {
    if (!_isDesktop) return;
    if (await windowManager.isMinimized()) {
      await windowManager.restore();
    }
    await windowManager.show();
    await windowManager.focus();
  }

  @override
  Future<void> hideToTray() async {
    if (!_isDesktop) return;
    await windowManager.hide();
  }

  @override
  Future<void> dispose() async {
    if (!_initialized || !_isDesktop) return;
    _quitting = true;
    trayManager.removeListener(this);
    windowManager.removeListener(this);
    await windowManager.setPreventClose(false);
    try {
      await trayManager.destroy();
    } catch (_) {
      // Ignore tray teardown errors on environments without a status notifier.
    }
    _initialized = false;
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(showWindow());
  }

  @override
  void onTrayIconRightMouseDown() {
    unawaited(_popUpMenuSafely());
  }

  @override
  void onWindowClose() {
    if (_quitting) return;
    if (_minimizeToTrayOnClose) {
      unawaited(windowManager.hide());
      return;
    }
    unawaited(_quitCleanly());
  }

  Future<void> _quitCleanly() async {
    if (_quitting) return;
    _quitting = true;
    try {
      await _onExitRequested?.call();
    } finally {
      await windowManager.setPreventClose(false);
      try {
        await trayManager.destroy();
      } catch (_) {
        // Ignore tray teardown errors on environments without a status notifier.
      }
      await windowManager.close();
    }
  }

  String _iconForSnapshot(ConnectionSnapshot snapshot) {
    if (snapshot.phase == ConnectionPhase.connected ||
        snapshot.phase == ConnectionPhase.connecting ||
        snapshot.phase == ConnectionPhase.preparing) {
      return switch (snapshot.activeEdition) {
        ClientEdition.pro => _proIcon,
        ClientEdition.terracotta => _terracottaIcon,
        ClientEdition.community => _communityIcon,
      };
    }
    return _idleIcon;
  }

  String _tooltipForSnapshot(ConnectionSnapshot snapshot) {
    final ip = snapshot.virtualIpv4.trim();
    final suffix = ip.isNotEmpty ? ' ($ip)' : '';
    return 'ET-ProComClient · ${snapshot.activeEdition.label} · ${snapshot.phase.label}$suffix';
  }

  Future<void> _applyIcon(String iconPath) async {
    if (_currentIconPath == iconPath) return;
    _currentIconPath = iconPath;
    try {
      await trayManager.setIcon(iconPath);
    } catch (_) {
      // Ignore asset lookup failure in non-bundled debug environments.
    }
  }

  Future<void> _applyTooltip(String tooltip) async {
    // tray_manager 0.5.x on Linux does not implement setToolTip.
    if (defaultTargetPlatform == TargetPlatform.linux) return;
    try {
      await trayManager.setToolTip(tooltip);
    } catch (_) {
      // Ignore unsupported tooltip updates on desktop backends.
    }
  }

  Future<void> _popUpMenuSafely() async {
    try {
      await trayManager.popUpContextMenu();
    } catch (_) {
      // Ignore if backend handles context menu natively or lacks a tray host.
    }
  }

  Future<void> _rebuildMenu() async {
    final connectedOrActive = _snapshot.phase.isActive;
    final busy = _snapshot.phase.isBusy;
    final edition = _snapshot.activeEdition;
    final statusLabel =
        '状态：${_snapshot.activeEdition.label} · ${_snapshot.phase.label}';

    final menu = Menu(
      items: <MenuItem>[
        MenuItem(key: 'status_header', label: statusLabel, disabled: true),
        MenuItem.separator(),
        MenuItem(
          key: 'show_window',
          label: '显示主窗口',
          onClick: (_) => unawaited(showWindow()),
        ),
        MenuItem(
          key: 'toggle_connection',
          label: connectedOrActive ? '断开连接' : '连接网络',
          disabled: busy,
          onClick: (_) => unawaited(_onToggleConnection?.call()),
        ),
        MenuItem.separator(),
        MenuItem.checkbox(
          key: 'switch_community',
          label: '切换到社区版',
          checked: edition == ClientEdition.community,
          disabled: busy,
          onClick: (_) =>
              unawaited(_onSwitchEdition?.call(ClientEdition.community)),
        ),
        MenuItem.checkbox(
          key: 'switch_pro',
          label: '切换到 Pro 版',
          checked: edition == ClientEdition.pro,
          disabled: busy,
          onClick: (_) => unawaited(_onSwitchEdition?.call(ClientEdition.pro)),
        ),
        MenuItem.checkbox(
          key: 'switch_terracotta',
          label: '切换到陶瓦联机',
          checked: edition == ClientEdition.terracotta,
          disabled: busy,
          onClick: (_) =>
              unawaited(_onSwitchEdition?.call(ClientEdition.terracotta)),
        ),
        MenuItem.separator(),
        MenuItem(
          key: 'exit_app',
          label: '退出程序',
          onClick: (_) => unawaited(_quitCleanly()),
        ),
      ],
    );

    try {
      await trayManager.setContextMenu(menu);
    } catch (_) {
      // Ignore menu registration failures when no desktop tray host is available.
    }
  }
}
