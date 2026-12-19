import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:et_procom_client/src/models/app_mode.dart';
import 'package:et_procom_client/src/models/community_config.dart';
import 'package:et_procom_client/src/models/pro_models.dart';
import 'package:et_procom_client/src/models/terracotta_models.dart';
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
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class _FakeProcess implements Process {
  _FakeProcess(this.pid);

  @override
  final int pid;

  final StreamController<List<int>> stdoutCtrl =
      StreamController<List<int>>.broadcast();
  final StreamController<List<int>> stderrCtrl =
      StreamController<List<int>>.broadcast();
  final Completer<int> _exitCompleter = Completer<int>();
  bool killed = false;

  @override
  Future<int> get exitCode => _exitCompleter.future;

  @override
  Stream<List<int>> get stdout => stdoutCtrl.stream;

  @override
  Stream<List<int>> get stderr => stderrCtrl.stream;

  @override
  IOSink get stdin => throw UnimplementedError();

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed = true;
    completeExit(0);
    return true;
  }

  void emitStdout(String text) {
    stdoutCtrl.add(utf8.encode(text));
  }

  void completeExit(int code) {
    if (!_exitCompleter.isCompleted) {
      _exitCompleter.complete(code);
    }
    unawaited(stdoutCtrl.close());
    unawaited(stderrCtrl.close());
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tempDir = await Directory.systemTemp.createTemp('etpcc_ctrl_test_');
    final coreDir = Directory(p.join(tempDir.path, 'core'));
    await coreDir.create(recursive: true);
    File(p.join(coreDir.path, 'easytier-core.exe')).writeAsStringSync('exe');
    File(p.join(coreDir.path, 'easytier-cli.exe')).writeAsStringSync('exe');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Community connect, redacted logging, and disconnect lifecycle',
      () async {
    final launchedArgs = <List<String>>[];
    final spawned = <_FakeProcess>[];

    final settingsStore = SettingsStore(supportDirProvider: () async => tempDir);
    await settingsStore.saveCommunityConfig(
      const CommunityConfig(
        networkName: 'alpha-net',
        networkSecret: 'super-secret-value',
      ),
    );

    final binaryManager = CoreBinaryManager(
      supportDirProvider: () async => tempDir,
      isWindowsOverride: true,
      commandExecutor: (exe, args) async {
        if (args.contains('--version')) {
          return ProcessResult(1, 0, 'easytier-core 2.6.4', '');
        }
        return ProcessResult(1, 0, '', '');
      },
    );

    final processRunner = CoreProcessRunner(
      isWindowsOverride: true,
      processStarter: (exe, args, {workingDirectory}) async {
        launchedArgs.add(args);
        final proc = _FakeProcess(100 + spawned.length);
        spawned.add(proc);
        return proc;
      },
    );

    final statusPoller = CoreStatusPoller(
      cliExecutor: (exe, args) async {
        if (args.contains('node')) {
          return ProcessResult(
            1,
            0,
            jsonEncode(<String, dynamic>{
              'virtual_ipv4': '10.144.144.1/24',
              'hostname': 'local-pc',
            }),
            '',
          );
        }
        return ProcessResult(
          1,
          0,
          jsonEncode(<Map<String, dynamic>>[
            <String, dynamic>{
              'cidr': '10.144.144.2/24',
              'hostname': 'peer-2',
              'cost': 'p2p',
              'lat_ms': '11.5',
            },
          ]),
          '',
        );
      },
    );

    final trayService = NoopTrayService();
    final controller = AppController(
      settingsStore: settingsStore,
      binaryManager: binaryManager,
      proConsoleClient: ProConsoleClient(
        httpClient: MockClient((_) async => http.Response('{}', 404)),
      ),
      processRunner: processRunner,
      statusPoller: statusPoller,
      trayService: trayService,
    );

    await controller.initialize();
    expect(controller.binaries?.isReady, isTrue);
    expect(controller.coreVersion, 'v2.6.4');

    await controller.connect();
    expect(controller.snapshot.phase, ConnectionPhase.connected);
    expect(controller.snapshot.activeEdition, ClientEdition.community);
    expect(launchedArgs.single, contains('alpha-net'));
    expect(launchedArgs.single, contains('super-secret-value'));

    // Verify stdout secret redaction and status polling
    spawned.single.emitStdout('connecting --network-secret super-secret-value\n');
    await controller.pollOnceNow();
    expect(controller.snapshot.virtualIpv4, '10.144.144.1');
    expect(controller.snapshot.remotePeers, hasLength(1));

    final joinedLogs = controller.logs.map((l) => l.message).join('\n');
    expect(joinedLogs, isNot(contains('super-secret-value')));

    await controller.disconnect();
    expect(controller.snapshot.phase, ConnectionPhase.disconnected);
    expect(spawned.single.killed, isTrue);

    controller.dispose();
  });

  test(
    'Mutual-exclusion Community <-> Pro switch and Pro single-network attach/detach',
    () async {
      final launchedCommands = <List<String>>[];
      final spawned = <_FakeProcess>[];
      final attachedNets = <String>[];
      final removedNodes = <String>[];

      final settingsStore = SettingsStore(
        supportDirProvider: () async => tempDir,
      );
      await settingsStore.saveCommunityConfig(
        const CommunityConfig(networkName: 'comm-net', networkSecret: 'pw'),
      );
      await settingsStore.saveProConfig(
        const ProConfig(
          selectedWorkspaceId: 'ws-1',
          selectedNetworkId: 'net-1',
          selectedNetworkName: 'Office Mesh',
          selectedRuntimeNetworkName: 'office_rt',
        ),
      );
      await settingsStore.saveProTokenSet(
        ProTokenSet(
          accessToken: 'pro-access',
          refreshToken: 'pro-refresh',
          expiresIn: 3600,
          obtainedAt: DateTime.now().toUtc(),
        ),
      );

      final machineId = await settingsStore.loadOrCreateMachineId();

      final mockHttp = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/auth/me') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'user': <String, dynamic>{
                'id': 'u-1',
                'email': 'u@test.com',
                'display_name': 'Tester',
              },
              'tenants': <Map<String, dynamic>>[
                <String, dynamic>{'id': 'ws-1', 'name': 'Workspace 1'},
              ],
            }),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/networks') {
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'net-1',
                'name': 'Office Mesh',
                'network_name': 'office_rt',
                'ipv4_cidr': '10.10.1.0/24',
              },
              <String, dynamic>{
                'id': 'net-2',
                'name': 'Home NAS',
                'network_name': 'home_rt',
                'ipv4_cidr': '10.10.2.0/24',
              },
            ]),
            200,
          );
        }
        if (path == '/api/v1/releases/latest') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'stable': <String, dynamic>{'version': '2.6.4'},
              'web_config_server_url': 'tcp://et-web.console.easytier.net:22020',
            }),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/device-enrollment-keys' &&
            request.method == 'GET') {
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'k-1',
                'display_name': 'Desktop Auto Key',
                'reusable': true,
              },
            ]),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/device-enrollment-keys/k-1/secret') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'bootstrap_token': 'secret-bootstrap-tok',
            }),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/devices') {
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'dev-local',
                'machine_id': machineId,
                'hostname': 'win-box',
                'approval_state': 'approved',
                'connectivity_state': 'online',
              },
            ]),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/networks/net-1/nodes' &&
            request.method == 'GET') {
          // Suppose net-1 is already attached after net-1 attach, or empty initially
          final attached = attachedNets.contains('net-1');
          return http.Response(
            jsonEncode(
              attached
                  ? <Map<String, dynamic>>[
                      <String, dynamic>{
                        'id': 'node-1',
                        'device_id': 'dev-local',
                        'machine_id': machineId,
                      },
                    ]
                  : <dynamic>[],
            ),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/networks/net-2/nodes' &&
            request.method == 'GET') {
          // Simulate net-2 previously had an old node attached before switch
          if (!removedNodes.contains('node-old-2')) {
            return http.Response(
              jsonEncode(<Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'node-old-2',
                  'device_id': 'dev-local',
                  'machine_id': machineId,
                },
              ]),
              200,
            );
          }
          return http.Response(jsonEncode(<dynamic>[]), 200);
        }
        if (path == '/api/v1/tenants/ws-1/networks/net-1/nodes' &&
            request.method == 'POST') {
          attachedNets.add('net-1');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'node': <String, dynamic>{'id': 'node-1'},
            }),
            200,
          );
        }
        if (path == '/api/v1/tenants/ws-1/networks/net-2/nodes' &&
            request.method == 'POST') {
          attachedNets.add('net-2');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'node': <String, dynamic>{'id': 'node-2'},
            }),
            200,
          );
        }
        if (path.endsWith('/remove') && request.method == 'POST') {
          final segments = request.url.pathSegments;
          removedNodes.add(segments[segments.length - 2]);
          return http.Response('{}', 200);
        }
        return http.Response('not found', 404);
      });

      final controller = AppController(
        settingsStore: settingsStore,
        binaryManager: CoreBinaryManager(
          supportDirProvider: () async => tempDir,
          isWindowsOverride: true,
          commandExecutor: (_, _) async => ProcessResult(1, 0, '2.6.4', ''),
        ),
        proConsoleClient: ProConsoleClient(httpClient: mockHttp),
        processRunner: CoreProcessRunner(
          isWindowsOverride: true,
          processStarter: (exe, args, {workingDirectory}) async {
            launchedCommands.add(args);
            final p = _FakeProcess(200 + spawned.length);
            spawned.add(p);
            return p;
          },
        ),
        statusPoller: CoreStatusPoller(
          cliExecutor: (_, _) async => ProcessResult(1, 0, '[]', ''),
        ),
        trayService: NoopTrayService(),
      );

      await controller.initialize();
      await controller.connect();
      expect(controller.snapshot.phase, ConnectionPhase.connected);
      expect(controller.snapshot.activeEdition, ClientEdition.community);
      expect(spawned, hasLength(1));

      // Switch Community -> Pro while connected (autoReconnectOnSwitch = true)
      await controller.switchEdition(ClientEdition.pro);
      expect(spawned[0].killed, isTrue);
      expect(spawned, hasLength(2));
      expect(controller.settings.activeEdition, ClientEdition.pro);
      expect(controller.snapshot.phase, ConnectionPhase.connected);
      expect(controller.snapshot.activeNetworkLabel, 'Office Mesh');

      // Verify bootstrap token was passed to core but redacted in logs
      expect(
        launchedCommands[1],
        contains('tcp://et-web.console.easytier.net:22020/secret-bootstrap-tok'),
      );
      expect(launchedCommands[1], contains('--secure-mode=true'));
      expect(launchedCommands[1], contains(machineId));
      expect(
        controller.logs.map((e) => e.message).join('\n'),
        isNot(contains('secret-bootstrap-tok')),
      );

      // Single-network exclusivity: net-1 attached and old net-2 node detached
      expect(attachedNets, contains('net-1'));
      expect(removedNodes, contains('node-old-2'));

      // Switching back Pro -> Community cleanly kills Pro core and starts Community
      await controller.switchEdition(ClientEdition.community);
      expect(spawned[1].killed, isTrue);
      expect(spawned, hasLength(3));
      expect(controller.snapshot.activeEdition, ClientEdition.community);
      expect(controller.snapshot.phase, ConnectionPhase.connected);

      await controller.shutdown();
      expect(spawned[2].killed, isTrue);
      controller.dispose();
    },
  );

  test(
    'Terracotta Host/Guest lifecycle, Scaffolding handshake, port-forward, and 3-way switching',
    () async {
      final launchedCommands = <List<String>>[];
      final spawned = <_FakeProcess>[];
      final portForwardCommands = <List<String>>[];

      // Real loopback Scaffolding server simulating a remote Host
      final remoteHostServer = TerracottaScaffoldingServer(
        mcPort: 25588,
        hostProfile: const TerracottaPlayerProfile(
          machineId: 'remote-host-id',
          name: 'RemoteHost',
          vendor: 'TerracottaTest',
          kind: 'HOST',
        ),
      );
      final remoteScaffoldingPort = await remoteHostServer.start(bindPort: 0);

      final coreDir = Directory(p.join(tempDir.path, 'core'));
      File(p.join(coreDir.path, 'easytier-core')).writeAsStringSync('exe');
      File(p.join(coreDir.path, 'easytier-cli')).writeAsStringSync('exe');

      final settingsStore = SettingsStore(
        supportDirProvider: () async => tempDir,
      );
      await settingsStore.saveCommunityConfig(
        const CommunityConfig(networkName: 'comm-net', networkSecret: 'pw'),
      );
      final room = TerracottaRoom.create();
      await settingsStore.saveTerracottaConfig(
        TerracottaConfig(
          role: TerracottaRole.host,
          roomCode: room.code,
          playerName: 'LocalHost',
          hostPort: 25565,
          enableLanBroadcast: false,
        ),
      );

      final controller = AppController(
        settingsStore: settingsStore,
        binaryManager: CoreBinaryManager(
          supportDirProvider: () async => tempDir,
          isWindowsOverride: false, // Test non-elevated works via --no-tun
          commandExecutor: (_, _) async => ProcessResult(1, 0, '2.6.4', ''),
        ),
        proConsoleClient: ProConsoleClient(
          httpClient: MockClient((_) async => http.Response('{}', 404)),
        ),
        processRunner: CoreProcessRunner(
          isWindowsOverride: false,
          processStarter: (exe, args, {workingDirectory}) async {
            launchedCommands.add(args);
            final proc = _FakeProcess(300 + spawned.length);
            spawned.add(proc);
            return proc;
          },
        ),
        statusPoller: CoreStatusPoller(
          cliExecutor: (_, args) async {
            if (args.contains('peer')) {
              return ProcessResult(
                1,
                0,
                jsonEncode(<Map<String, dynamic>>[
                  <String, dynamic>{
                    'ipv4': '10.144.144.1',
                    'hostname':
                        'scaffolding-mc-server-$remoteScaffoldingPort',
                    'cost': 'p2p',
                    'lat_ms': '10.2',
                  },
                ]),
                '',
              );
            }
            return ProcessResult(1, 0, '{}', '');
          },
        ),
        portForwarder: TerracottaPortForwarder(
          cliExecutor: (_, args) async {
            portForwardCommands.add(args);
            return ProcessResult(1, 0, 'ok', '');
          },
        ),
        terracottaNodeListService: TerracottaNodeListService(
          regionOverride: 'CN',
          httpClient: MockClient((request) async {
            if (request.url.toString() == TerracottaConfig.hmclNodeListUrl) {
              return http.Response(
                jsonEncode(<Map<String, dynamic>>[
                  <String, dynamic>{
                    'url': 'tcp://hmcl-cn.example.net:11010',
                    'region': 'CN',
                  },
                  <String, dynamic>{
                    'url': 'tcp://hmcl-us.example.net:11010',
                    'region': 'US',
                  },
                ]),
                200,
              );
            }
            return http.Response('[]', 200);
          }),
        ),
        terracottaClientConnector: (host, _) =>
            TerracottaScaffoldingClient.connect(host, remoteScaffoldingPort),
        trayService: NoopTrayService(),
        terracottaDiscoveryPollInterval: const Duration(milliseconds: 20),
        terracottaPingRetryInterval: const Duration(milliseconds: 20),
        terracottaHeartbeatInterval: const Duration(seconds: 60),
      );

      try {
        await controller.initialize();

        // 1. Start in Community, then switch mutually exclusively to Terracotta Host
        await controller.connect();
        expect(controller.snapshot.activeEdition, ClientEdition.community);
        expect(controller.snapshot.phase, ConnectionPhase.connected);

        await controller.switchEdition(ClientEdition.terracotta);
        expect(spawned[0].killed, isTrue);
        expect(controller.snapshot.activeEdition, ClientEdition.terracotta);
        expect(controller.snapshot.phase, ConnectionPhase.connected);
        expect(controller.terracottaState.activeRole, TerracottaRole.host);
        expect(controller.terracottaState.activeRoomCode, room.code);
        expect(controller.snapshot.virtualIpv4, '10.144.144.1');
        expect(launchedCommands[1], contains('--no-tun'));
        expect(launchedCommands[1], contains(room.networkName));
        expect(
          launchedCommands[1],
          containsAllInOrder(<String>['--peers', 'tcp://hmcl-cn.example.net:11010']),
        );
        expect(
          launchedCommands[1],
          isNot(contains('tcp://hmcl-us.example.net:11010')),
        );
        for (final node in TerracottaConfig.builtinPublicNodes) {
          expect(launchedCommands[1], containsAllInOrder(<String>['--peers', node]));
        }
        expect(
          controller.logs.map((e) => e.message).join('\n'),
          isNot(contains(room.networkSecret)),
        );

        // 2. Disconnect, switch to Guest role, verify discovery + port-forward + handshake
        await controller.disconnect();
        expect(spawned[1].killed, isTrue);

        await controller.updateTerracottaConfig(
          controller.terracottaConfig.copyWith(
            role: TerracottaRole.guest,
            roomCode: room.code,
            playerName: 'GuestPlayer',
          ),
        );
        await controller.connect();

        expect(controller.snapshot.phase, ConnectionPhase.connected);
        expect(controller.terracottaState.activeRole, TerracottaRole.guest);
        expect(controller.terracottaState.remoteMcPort, 25588);
        expect(
          controller.terracottaState.localJoinAddress,
          startsWith('127.0.0.1'),
        );
        expect(
          controller.terracottaState.profiles.map((p) => p.name),
          containsAll(<String>['RemoteHost', 'GuestPlayer']),
        );
        // 1 TCP scaffolding forward + 1 TCP MC forward + 1 UDP MC forward
        expect(portForwardCommands, hasLength(3));
        expect(portForwardCommands[0], contains('tcp'));
        expect(portForwardCommands[1], contains('tcp'));
        expect(portForwardCommands[2], contains('udp'));

        await controller.shutdown();
        expect(spawned[2].killed, isTrue);
      } finally {
        controller.dispose();
        await remoteHostServer.stop();
      }
    },
  );
}
