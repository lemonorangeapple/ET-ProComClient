import 'package:et_procom_client/src/models/community_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CommunityConfig validation', () {
    test('rejects empty network name', () {
      const config = CommunityConfig();
      expect(config.validate(), isNotNull);
    });

    test('rejects missing or invalid static IPv4 when dhcp is false', () {
      const emptyIp = CommunityConfig(networkName: 'net-a', dhcp: false);
      expect(emptyIp.validate(), isNotNull);

      const badIp = CommunityConfig(
        networkName: 'net-a',
        dhcp: false,
        ipv4: '999.1.2.3',
      );
      expect(badIp.validate(), isNotNull);

      const goodIp = CommunityConfig(
        networkName: 'net-a',
        dhcp: false,
        ipv4: '10.144.144.2/24',
      );
      expect(goodIp.validate(), isNull);
    });

    test('rejects invalid peer URI scheme and validates numeric bounds', () {
      const badPeer = CommunityConfig(
        networkName: 'net-a',
        peerUris: <String>['not-a-uri'],
      );
      expect(badPeer.validate(), isNotNull);

      const badPort = CommunityConfig(networkName: 'net-a', rpcPortalPort: 0);
      expect(badPort.validate(), isNotNull);

      const badMtu = CommunityConfig(networkName: 'net-a', mtu: 200);
      expect(badMtu.validate(), isNotNull);

      const badSocks = CommunityConfig(networkName: 'net-a', socks5Port: 70000);
      expect(badSocks.validate(), isNotNull);

      const badThreads = CommunityConfig(
        networkName: 'net-a',
        multiThread: true,
        multiThreadCount: 1,
      );
      expect(badThreads.validate(), isNotNull);
    });
  });

  group('CommunityConfig CLI generation & serialization', () {
    test('generates expected basic and advanced CLI arguments', () {
      const config = CommunityConfig(
        networkName: 'home-mesh',
        networkSecret: 'super-secret-123',
        peerUris: <String>[
          'tcp://peer.example.com:11010',
          'udp://1.2.3.4:11010',
        ],
        dhcp: false,
        ipv4: '10.144.144.10',
        hostname: 'win-desktop',
        mtu: 1360,
        rpcPortalPort: 15999,
        noListener: true,
        proxyNetworks: <String>['192.168.10.0/24'],
        enableKcpProxy: true,
        enableUdpFec: true,
        encryptionAlgorithm: 'aes-gcm-256',
        acceptDns: true,
        tldDnsZone: 'home.et.',
        bindDevice: false,
        extraArgs: '--custom-flag "hello world" C:\\easytier\\extra.toml',
      );

      expect(config.validate(), isNull);
      final args = config.toCliArguments();
      expect(args, containsAllInOrder(<String>['--network-name', 'home-mesh']));
      expect(
        args,
        containsAllInOrder(<String>['--network-secret', 'super-secret-123']),
      );
      expect(args, containsAllInOrder(<String>['--ipv4', '10.144.144.10']));
      expect(args, isNot(contains('--dhcp')));
      expect(
        args,
        containsAllInOrder(<String>[
          '--peers',
          'tcp://peer.example.com:11010',
          '--peers',
          'udp://1.2.3.4:11010',
        ]),
      );
      expect(args, containsAllInOrder(<String>['--hostname', 'win-desktop']));
      expect(
        args,
        containsAllInOrder(<String>['--rpc-portal', '127.0.0.1:15999']),
      );
      expect(args, contains('--no-listener'));
      expect(args, contains('--enable-kcp-proxy'));
      expect(args, contains('--enable-udp-fec'));
      expect(
        args,
        containsAllInOrder(<String>['--encryption-algorithm', 'aes-gcm-256']),
      );
      expect(args, contains('--accept-dns'));
      expect(args, containsAllInOrder(<String>['--tld-dns-zone', 'home.et.']));
      expect(args, contains('--bind-device=false'));
      expect(args, contains('--custom-flag'));
      expect(args, contains('hello world'));
      expect(args, contains('C:\\easytier\\extra.toml'));
      expect(config.advancedOptionCount, greaterThanOrEqualTo(10));
    });

    test('redacts network secret in command preview', () {
      const config = CommunityConfig(
        networkName: 'my-net',
        networkSecret: 'top-secret-password',
        extraArgs: '--network-secret=inline-secret',
      );

      final preview = config.toRedactedCommandPreview();
      expect(preview, contains('--network-name my-net'));
      expect(preview, isNot(contains('top-secret-password')));
      expect(preview, isNot(contains('inline-secret')));
      expect(preview, contains('******'));
    });

    test('JSON round-trip preserves all fields', () {
      const original = CommunityConfig(
        networkName: 'lab',
        networkSecret: 'pw',
        peerUris: <String>['wss://relay.example.com:11012'],
        dhcp: false,
        ipv4: '10.10.0.5',
        hostname: 'node-5',
        mtu: 1400,
        latencyFirst: true,
        compression: 'zstd',
        enableQuicProxy: true,
        disableSymHolePunching: true,
        bindDevice: false,
        consoleLogLevel: 'debug',
      );

      final restored = CommunityConfig.fromJson(original.toJson());
      expect(restored.networkName, original.networkName);
      expect(restored.networkSecret, original.networkSecret);
      expect(restored.peerUris, original.peerUris);
      expect(restored.dhcp, original.dhcp);
      expect(restored.ipv4, original.ipv4);
      expect(restored.hostname, original.hostname);
      expect(restored.mtu, original.mtu);
      expect(restored.latencyFirst, original.latencyFirst);
      expect(restored.compression, original.compression);
      expect(restored.enableQuicProxy, original.enableQuicProxy);
      expect(restored.disableSymHolePunching, original.disableSymHolePunching);
      expect(restored.bindDevice, original.bindDevice);
      expect(restored.consoleLogLevel, original.consoleLogLevel);
    });

    test('has no built-in default peer URIs', () {
      expect(const CommunityConfig().peerUris, isEmpty);
      expect(CommunityConfig.fromJson(const <String, dynamic>{}).peerUris, isEmpty);
    });
  });
}
