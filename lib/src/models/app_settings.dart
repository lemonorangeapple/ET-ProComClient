import 'package:material_ui/material_ui.dart';

import 'app_mode.dart';

enum CoreBinarySource {
  managed('managed', '内置托管下载'),
  custom('custom', '自定义本地路径');

  const CoreBinarySource(this.id, this.label);

  final String id;
  final String label;

  static CoreBinarySource fromId(String? value) {
    return switch (value?.trim()) {
      'custom' => CoreBinarySource.custom,
      _ => CoreBinarySource.managed,
    };
  }
}

enum DownloadMirror {
  auto('auto', '自动回退 (Gitee → 加速代理 → GitHub)'),
  gitee('gitee', 'Gitee 镜像'),
  ghProxy('gh_proxy', 'ghfast.top 代理'),
  github('github', 'GitHub 直连');

  const DownloadMirror(this.id, this.label);

  final String id;
  final String label;

  static DownloadMirror fromId(String? value) {
    return switch (value?.trim()) {
      'gitee' => DownloadMirror.gitee,
      'gh_proxy' => DownloadMirror.ghProxy,
      'github' => DownloadMirror.github,
      _ => DownloadMirror.auto,
    };
  }
}

enum AppThemePreference {
  system('system', '跟随系统', ThemeMode.system),
  light('light', '浅色模式', ThemeMode.light),
  dark('dark', '深色模式', ThemeMode.dark);

  const AppThemePreference(this.id, this.label, this.themeMode);

  final String id;
  final String label;
  final ThemeMode themeMode;

  static AppThemePreference fromId(String? value) {
    return switch (value?.trim()) {
      'light' => AppThemePreference.light,
      'dark' => AppThemePreference.dark,
      _ => AppThemePreference.system,
    };
  }
}

class AppSettings {
  const AppSettings({
    this.activeEdition = ClientEdition.community,
    this.coreBinarySource = CoreBinarySource.managed,
    this.customCorePath = '',
    this.customCliPath = '',
    this.downloadMirror = DownloadMirror.auto,
    this.preferredCoreVersion = '',
    this.minimizeToTrayOnClose = true,
    this.startMinimizedToTray = false,
    this.autoReconnectOnSwitch = true,
    this.themePreference = AppThemePreference.system,
  });

  static const String fallbackCoreVersion = 'v2.6.4';

  final ClientEdition activeEdition;
  final CoreBinarySource coreBinarySource;
  final String customCorePath;
  final String customCliPath;
  final DownloadMirror downloadMirror;
  final String preferredCoreVersion;
  final bool minimizeToTrayOnClose;
  final bool startMinimizedToTray;
  final bool autoReconnectOnSwitch;
  final AppThemePreference themePreference;

  AppSettings copyWith({
    ClientEdition? activeEdition,
    CoreBinarySource? coreBinarySource,
    String? customCorePath,
    String? customCliPath,
    DownloadMirror? downloadMirror,
    String? preferredCoreVersion,
    bool? minimizeToTrayOnClose,
    bool? startMinimizedToTray,
    bool? autoReconnectOnSwitch,
    AppThemePreference? themePreference,
  }) {
    return AppSettings(
      activeEdition: activeEdition ?? this.activeEdition,
      coreBinarySource: coreBinarySource ?? this.coreBinarySource,
      customCorePath: customCorePath ?? this.customCorePath,
      customCliPath: customCliPath ?? this.customCliPath,
      downloadMirror: downloadMirror ?? this.downloadMirror,
      preferredCoreVersion: preferredCoreVersion ?? this.preferredCoreVersion,
      minimizeToTrayOnClose:
          minimizeToTrayOnClose ?? this.minimizeToTrayOnClose,
      startMinimizedToTray: startMinimizedToTray ?? this.startMinimizedToTray,
      autoReconnectOnSwitch:
          autoReconnectOnSwitch ?? this.autoReconnectOnSwitch,
      themePreference: themePreference ?? this.themePreference,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'active_edition': activeEdition.id,
      'core_binary_source': coreBinarySource.id,
      'custom_core_path': customCorePath,
      'custom_cli_path': customCliPath,
      'download_mirror': downloadMirror.id,
      'preferred_core_version': preferredCoreVersion,
      'minimize_to_tray_on_close': minimizeToTrayOnClose,
      'start_minimized_to_tray': startMinimizedToTray,
      'auto_reconnect_on_switch': autoReconnectOnSwitch,
      'theme_preference': themePreference.id,
    };
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      activeEdition: ClientEdition.fromId(json['active_edition']?.toString()),
      coreBinarySource: CoreBinarySource.fromId(
        json['core_binary_source']?.toString(),
      ),
      customCorePath: json['custom_core_path']?.toString() ?? '',
      customCliPath: json['custom_cli_path']?.toString() ?? '',
      downloadMirror: DownloadMirror.fromId(json['download_mirror']?.toString()),
      preferredCoreVersion: json['preferred_core_version']?.toString() ?? '',
      minimizeToTrayOnClose: json['minimize_to_tray_on_close'] is bool
          ? json['minimize_to_tray_on_close'] as bool
          : true,
      startMinimizedToTray: json['start_minimized_to_tray'] == true,
      autoReconnectOnSwitch: json['auto_reconnect_on_switch'] is bool
          ? json['auto_reconnect_on_switch'] as bool
          : true,
      themePreference: AppThemePreference.fromId(
        json['theme_preference']?.toString(),
      ),
    );
  }
}
