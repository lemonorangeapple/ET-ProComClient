import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'src/services/core_binary_manager.dart';
import 'src/services/core_process_runner.dart';
import 'src/services/core_status_poller.dart';
import 'src/services/pro_console_client.dart';
import 'src/services/settings_store.dart';
import 'src/services/tray_service.dart';
import 'src/state/app_controller.dart';
import 'src/theme/app_theme.dart';
import 'src/ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settingsStore = SettingsStore();
  final binaryManager = CoreBinaryManager(
    supportDirProvider: settingsStore.getSupportDirectory,
  );
  final proConsoleClient = ProConsoleClient();
  final processRunner = CoreProcessRunner();
  final statusPoller = CoreStatusPoller();
  final isDesktop =
      !kIsWeb &&
      (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
  final TrayService trayService =
      isDesktop ? DesktopTrayService() : NoopTrayService();

  final controller = AppController(
    settingsStore: settingsStore,
    binaryManager: binaryManager,
    proConsoleClient: proConsoleClient,
    processRunner: processRunner,
    statusPoller: statusPoller,
    trayService: trayService,
  );

  await controller.initialize();

  await trayService.initialize(
    startMinimized: controller.settings.startMinimizedToTray,
    minimizeToTrayOnClose: controller.settings.minimizeToTrayOnClose,
    onToggleConnection: () => controller.toggleConnection(),
    onSwitchEdition: (edition) => controller.switchEdition(edition),
    onExitRequested: () => controller.shutdown(),
  );
  await trayService.updateSnapshot(controller.snapshot);

  runApp(
    EtProComClientApp(
      controller: controller,
      onMinimizeToTray: isDesktop ? () => trayService.hideToTray() : null,
    ),
  );
}

class EtProComClientApp extends StatelessWidget {
  const EtProComClientApp({
    super.key,
    required this.controller,
    this.onMinimizeToTray,
  });

  final AppController controller;
  final Future<void> Function()? onMinimizeToTray;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final edition = controller.settings.activeEdition;
        final appWidget = MaterialApp(
          title: 'ET-ProComClient',
          debugShowCheckedModeBanner: false,
          locale: const Locale('zh', 'CN'),
          theme: AppTheme.light(edition: edition),
          darkTheme: AppTheme.dark(edition: edition),
          themeMode: controller.settings.themePreference.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 280),
          themeAnimationCurve: Curves.easeOutCubic,
          home: HomePage(
            controller: controller,
            onMinimizeToTray: onMinimizeToTray,
          ),
        );

        // Avoid Windows accessibility AXTree stderr spam on dynamic overlays/lists.
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
          return ExcludeSemantics(child: appWidget);
        }
        return appWidget;
      },
    );
  }
}
