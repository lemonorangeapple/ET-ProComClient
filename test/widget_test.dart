import 'dart:convert';
import 'dart:io';

import 'package:et_procom_client/main.dart';
import 'package:et_procom_client/src/models/app_mode.dart';
import 'package:et_procom_client/src/models/community_config.dart';
import 'package:et_procom_client/src/services/core_binary_manager.dart';
import 'package:et_procom_client/src/services/core_process_runner.dart';
import 'package:et_procom_client/src/services/core_status_poller.dart';
import 'package:et_procom_client/src/services/pro_console_client.dart';
import 'package:et_procom_client/src/services/settings_store.dart';
import 'package:et_procom_client/src/services/terracotta_scaffolding_service.dart';
import 'package:et_procom_client/src/services/tray_service.dart';
import 'package:et_procom_client/src/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('etpcc_widget_test_');
    final coreDir = Directory(p.join(tempDir.path, 'core'));
    await coreDir.create(recursive: true);
    File(p.join(coreDir.path, 'easytier-core')).writeAsStringSync('bin');
    File(p.join(coreDir.path, 'easytier-cli')).writeAsStringSync('bin');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<AppController> createReadyController({http.Client? httpClient}) async {
    final store = SettingsStore(supportDirProvider: () async => tempDir);
    await store.saveCommunityConfig(
      const CommunityConfig(networkName: 'test-net', networkSecret: 'pw'),
    );
    final controller = AppController(
      settingsStore: store,
      binaryManager: CoreBinaryManager(
        supportDirProvider: () async => tempDir,
        isWindowsOverride: false,
        commandExecutor: (executable, _) async =>
            executable == 'id'
                ? ProcessResult(1, 0, '0\n', '')
                : ProcessResult(1, 0, '2.6.4', ''),
      ),
      proConsoleClient: ProConsoleClient(
        httpClient:
            httpClient ?? MockClient((_) async => http.Response('{}', 404)),
      ),
      processRunner: CoreProcessRunner(isWindowsOverride: false),
      statusPoller: CoreStatusPoller(),
      terracottaNodeListService: TerracottaNodeListService(
        regionOverride: 'CN',
        httpClient: MockClient((_) async => http.Response('[]', 200)),
      ),
      trayService: NoopTrayService(),
      urlLauncher: (_) async => true,
    );
    await controller.initialize();
    return controller;
  }

  testWidgets(
    'Compact 450x700 window renders Community, Pro login, and sub-pages cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(450, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockClient = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/device') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'device_code': 'dc-1',
              'user_code': 'WXYZ-1234',
              'verification_uri': 'https://console.easytier.net/device',
              'verification_uri_complete':
                  'https://console.easytier.net/device?user_code=WXYZ-1234',
              'expires_in': 600,
              'interval': 60,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{'error': 'authorization_pending'}),
          400,
        );
      });

      SharedPreferences.setMockInitialValues(<String, Object>{});
      final controller = await tester.runAsync(
        () => createReadyController(httpClient: mockClient),
      );
      expect(controller, isNotNull);
      addTearDown(controller!.dispose);

      await tester.pumpWidget(EtProComClientApp(controller: controller));
      await tester.pumpAndSettle();

      // Main minimalist home elements
      expect(find.text('ET-ProComClient'), findsOneWidget);
      expect(find.text('社区版'), findsOneWidget);
      expect(find.text('Pro 版'), findsOneWidget);
      expect(find.text('单网络基础参数'), findsOneWidget);
      expect(find.text('填入官方公共节点'), findsNothing);
      expect(find.text('连接'), findsOneWidget);

      // Switch to Pro Edition
      await tester.tap(find.text('Pro 版'));
      await tester.pumpAndSettle();
      expect(controller.settings.activeEdition, ClientEdition.pro);
      expect(find.text('EasyTier Pro 单网络接入'), findsOneWidget);
      expect(find.text('控制台设备码登录'), findsOneWidget);

      // Trigger device-code auth prompt UI
      await tester.tap(find.text('控制台设备码登录'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('WXYZ-1234'), findsOneWidget);
      expect(find.text('取消登录'), findsOneWidget);

      await tester.tap(find.text('取消登录'));
      await tester.pumpAndSettle();

      // Open Advanced Settings -> switch through all 4 tabs
      await tester.tap(find.byTooltip('高级设置'));
      await tester.pumpAndSettle();
      expect(find.text('社区版'), findsOneWidget);
      await tester.tap(find.text('社区版'));
      await tester.pumpAndSettle();
      expect(find.text('网络与路由'), findsOneWidget);
      await tester.tap(find.text('陶瓦联机'));
      await tester.pumpAndSettle();
      expect(find.text('陶瓦联机参数（Scaffolding 协议）'), findsOneWidget);
      expect(
        find.text('内置陶瓦公共节点（与 HMCL / 陶瓦官方统一，已锁定）'),
        findsOneWidget,
      );
      await tester.tap(find.text('内核与系统'));
      await tester.pumpAndSettle();
      expect(find.text('EasyTier 内核来源'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to Terracotta mode on home screen
      await tester.tap(find.text('陶瓦联机'));
      await tester.pumpAndSettle();
      expect(controller.settings.activeEdition, ClientEdition.terracotta);
      expect(find.text('陶瓦联机（Minecraft）'), findsOneWidget);
      expect(find.text('创建房间（房主）'), findsOneWidget);
      expect(find.text('加入房间（房客）'), findsOneWidget);
      expect(
        find.text('内置陶瓦公共节点（与 HMCL / 陶瓦官方统一，已锁定）'),
        findsNothing,
      );
      expect(find.text('复用社区版节点'), findsNothing);

      await tester.tap(find.byTooltip('生成随机邀请码'));
      await tester.pumpAndSettle();
      expect(controller.terracottaConfig.roomCode, startsWith('U/'));

      await tester.tap(find.text('加入房间（房客）'));
      await tester.pumpAndSettle();
      expect(find.textContaining('校验通过：scaffolding-mc-'), findsOneWidget);

      // Open PeersPage and LogsPage
      await tester.tap(find.byTooltip('节点详情'));
      await tester.pumpAndSettle();
      expect(find.text('节点与连接详情'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('运行日志'));
      await tester.pumpAndSettle();
      expect(find.text('运行日志'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );
}
