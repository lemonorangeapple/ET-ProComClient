import 'dart:convert';
import 'dart:math';

import 'package:et_procom_client/src/models/terracotta_models.dart';
import 'package:et_procom_client/src/services/terracotta_scaffolding_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('TerracottaRoom codec', () {
    test('creates valid base-34 room codes divisible by 7', () {
      final room = TerracottaRoom.create(random: Random(42));
      expect(room.code.length, 21);
      expect(room.code.startsWith('U/'), isTrue);
      expect(room.seed % BigInt.from(7), BigInt.zero);
      expect(room.networkName, startsWith('scaffolding-mc-'));
      expect(room.networkSecret.length, 9);

      final parsed = TerracottaRoom.tryParse(room.code);
      expect(parsed, isNotNull);
      expect(parsed!.code, room.code);
      expect(parsed.networkName, room.networkName);
      expect(parsed.networkSecret, room.networkSecret);
    });

    test('extracts room code from pasted chat text and normalizes I/O', () {
      final room = TerracottaRoom.create(random: Random(12345));
      // Replace 1 -> I and 0 -> O if present, and wrap in Chinese chat text
      final noisy = '快来联机吧：${room.code.toLowerCase().replaceAll('1', 'i').replaceAll('0', 'o')} 快点！';
      final parsed = TerracottaRoom.tryParse(noisy);
      expect(parsed, isNotNull);
      expect(parsed!.code, room.code);
    });

    test('rejects invalid room codes and checksum failures', () {
      expect(TerracottaRoom.tryParse(''), isNull);
      expect(TerracottaRoom.tryParse('U/ABCD-1234'), isNull);
      final valid = TerracottaRoom.create(random: Random(99));
      // Flip last char to break mod-7 checksum
      final last = valid.code[valid.code.length - 1];
      final alt = last == '0' ? '1' : '0';
      final corrupted = '${valid.code.substring(0, valid.code.length - 1)}$alt';
      expect(TerracottaRoom.tryParse(corrupted), isNull);
    });

    test('parses scaffolding port from hostname strictly within (1024, 65535]', () {
      expect(
        TerracottaRoom.parseScaffoldingPortFromHostname(
          'scaffolding-mc-server-33768',
        ),
        33768,
      );
      expect(
        TerracottaRoom.parseScaffoldingPortFromHostname(
          'scaffolding-mc-server-77844',
        ),
        isNull,
      );
      expect(
        TerracottaRoom.parseScaffoldingPortFromHostname(
          'scaffolding-mc-server-1024',
        ),
        isNull,
      );
      expect(
        TerracottaRoom.parseScaffoldingPortFromHostname(
          'scaffolding-mc-server-n8',
        ),
        isNull,
      );
      expect(
        TerracottaRoom.parseScaffoldingPortFromHostname('other-host'),
        isNull,
      );
    });
  });

  group('TerracottaConfig validation, CLI args, redaction & JSON', () {
    test('locks official built-in public nodes and defaults p2pOnly to true', () {
      const config = TerracottaConfig();
      expect(TerracottaConfig.builtinPublicNodes, hasLength(4));
      expect(
        TerracottaConfig.builtinPublicNodes,
        containsAll(<String>[
          'tcp://public.easytier.top:11010',
          'tcp://public2.easytier.cn:54321',
          'https://etnode.zkitefly.eu.org/node1',
          'https://etnode.zkitefly.eu.org/node2',
        ]),
      );
      expect(config.p2pOnly, isTrue);
      expect(config.validate(), isNull);

      // Persisted JSON cannot override built-in public nodes.
      final tampered = TerracottaConfig.fromJson(const <String, dynamic>{
        'peer_uris': <String>['tcp://evil.example.com:11010'],
      });
      expect(tampered.p2pOnly, isTrue);
      final room = TerracottaRoom.create(random: Random(1));
      final args = tampered.buildGuestCoreArguments(room: room);
      expect(args, isNot(contains('tcp://evil.example.com:11010')));
      for (final node in TerracottaConfig.builtinPublicNodes) {
        expect(args, containsAllInOrder(<String>['--peers', node]));
      }
    });

    test('validates guest room code, host port, and RPC port', () {
      const badGuest = TerracottaConfig(
        role: TerracottaRole.guest,
        roomCode: 'invalid',
      );
      expect(badGuest.validate(), isNotNull);

      const badPort = TerracottaConfig(
        role: TerracottaRole.host,
        hostPort: 70000,
      );
      expect(badPort.validate(), isNotNull);

      const badRpc = TerracottaConfig(
        role: TerracottaRole.host,
        rpcPortalPort: 0,
      );
      expect(badRpc.validate(), isNotNull);
    });

    test('builds protocol-exact host and guest CLI arguments', () {
      final room = TerracottaRoom.create(random: Random(7));
      const hostConfig = TerracottaConfig(
        role: TerracottaRole.host,
        hostPort: 25565,
        p2pOnly: true,
        rpcPortalPort: 15890,
      );
      final hostArgs = hostConfig.buildHostCoreArguments(
        room: room,
        scaffoldingPort: 33768,
      );
      expect(hostArgs, containsAllInOrder(<String>['--network-name', room.networkName]));
      expect(hostArgs, containsAllInOrder(<String>['--network-secret', room.networkSecret]));
      for (final node in TerracottaConfig.builtinPublicNodes) {
        expect(hostArgs, containsAllInOrder(<String>['--peers', node]));
      }
      expect(hostArgs, contains('--no-tun'));
      expect(hostArgs, contains('--compression=zstd'));
      expect(hostArgs, contains('--multi-thread'));
      expect(hostArgs, contains('--latency-first'));
      expect(hostArgs, contains('--enable-kcp-proxy'));
      expect(hostArgs, contains('--p2p-only'));
      expect(
        hostArgs,
        containsAllInOrder(<String>['--hostname', 'scaffolding-mc-server-33768']),
      );
      expect(hostArgs, containsAllInOrder(<String>['--ipv4', '10.144.144.1']));
      expect(hostArgs, contains('--tcp-whitelist=33768'));
      expect(hostArgs, contains('--tcp-whitelist=25565'));
      expect(hostArgs, contains('--udp-whitelist=25565'));

      final preview = hostConfig
          .copyWith(roomCode: room.code)
          .toRedactedCommandPreview();
      expect(preview, isNot(contains(room.networkSecret)));
      expect(preview, contains('******'));

      const guestConfig = TerracottaConfig(role: TerracottaRole.guest);
      final guestArgs = guestConfig.buildGuestCoreArguments(room: room);
      expect(guestArgs, contains('--dhcp'));
      expect(guestArgs, contains('--tcp-whitelist=0'));
      expect(guestArgs, contains('--udp-whitelist=0'));
      expect(guestArgs, contains('--no-tun'));
      for (final node in TerracottaConfig.builtinPublicNodes) {
        expect(guestArgs, containsAllInOrder(<String>['--peers', node]));
      }
    });

    test('JSON round-trip preserves all fields', () {
      const original = TerracottaConfig(
        role: TerracottaRole.guest,
        roomCode: 'U/0000-0000-0000-0000',
        playerName: 'Steve',
        hostPort: 30000,
        p2pOnly: false,
        enableLanBroadcast: false,
        rpcPortalPort: 15999,
        consoleLogLevel: 'debug',
        extraArgs: '--disable-sym-hole-punching',
      );
      final restored = TerracottaConfig.fromJson(original.toJson());
      expect(restored.role, original.role);
      expect(restored.roomCode, original.roomCode);
      expect(restored.playerName, original.playerName);
      expect(restored.hostPort, original.hostPort);
      expect(restored.p2pOnly, original.p2pOnly);
      expect(restored.enableLanBroadcast, original.enableLanBroadcast);
      expect(restored.rpcPortalPort, original.rpcPortalPort);
      expect(restored.consoleLogLevel, original.consoleLogLevel);
      expect(restored.extraArgs, original.extraArgs);
    });

    test('mergePublicNodes deduplicates and preserves HMCL dynamic priority', () {
      final merged = TerracottaConfig.mergePublicNodes(<String>[
        'tcp://hmcl-1.example.net:11010',
        'tcp://public.easytier.top:11010',
        '  ',
        'tcp://hmcl-1.example.net:11010',
      ]);
      expect(merged.first, 'tcp://hmcl-1.example.net:11010');
      expect(
        merged.where((n) => n == 'tcp://public.easytier.top:11010'),
        hasLength(1),
      );
      expect(merged, hasLength(5));
    });
  });

  group('TerracottaNodeListService (HMCL unified)', () {
    test('detectMachineRegion parses locale strings', () {
      expect(TerracottaNodeListService.detectMachineRegion('zh_CN.UTF-8'), 'CN');
      expect(TerracottaNodeListService.detectMachineRegion('zh-Hans-CN'), 'CN');
      expect(TerracottaNodeListService.detectMachineRegion('en_US'), 'US');
      expect(TerracottaNodeListService.detectMachineRegion('C'), '');
    });

    test('filters HMCL nodes by region and ignores invalid entries', () async {
      final service = TerracottaNodeListService(
        regionOverride: 'CN',
        httpClient: MockClient((request) async {
          expect(request.url.toString(), TerracottaConfig.hmclNodeListUrl);
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{'url': 'https://global.example.net/node', 'region': null},
              <String, dynamic>{'url': 'tcp://cn.example.net:11010', 'region': 'cn'},
              <String, dynamic>{'url': 'tcp://us.example.net:11010', 'region': 'US'},
              <String, dynamic>{'url': 'not-a-url', 'region': 'CN'},
            ]),
            200,
          );
        }),
      );

      final unified = await service.resolveUnifiedPublicNodes();
      expect(unified, contains('https://global.example.net/node'));
      expect(unified, contains('tcp://cn.example.net:11010'));
      expect(unified, isNot(contains('tcp://us.example.net:11010')));
      expect(unified, isNot(contains('not-a-url')));
      for (final node in TerracottaConfig.builtinPublicNodes) {
        expect(unified, contains(node));
      }
      service.dispose();
    });

    test('falls back cleanly to built-in official nodes on HTTP error', () async {
      final service = TerracottaNodeListService(
        regionOverride: 'CN',
        httpClient: MockClient((_) async => http.Response('err', 500)),
      );
      final unified = await service.resolveUnifiedPublicNodes();
      expect(unified, equals(TerracottaConfig.builtinPublicNodes));
      service.dispose();
    });
  });
}
