import 'dart:convert';
import 'dart:io';

import 'package:et_procom_client/src/services/core_status_poller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CoreStatusPoller JSON parsing & speed calculation', () {
    test('parses verbose EasyTier route+peer JSON and uint32 IPv4', () {
      // 10.144.144.2 = (10<<24)|(144<<16)|(144<<8)|2 = 177246210
      final payload = jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'route': <String, dynamic>{
            'ipv4_addr': <String, dynamic>{
              'address': <String, dynamic>{'addr': 177246210},
              'network_length': 24,
            },
            'hostname': 'nas-box',
            'cost': 1,
            'version': '2.6.4',
            'stun_info': <String, dynamic>{'udp_nat_type': 'FullCone'},
          },
          'peer': <String, dynamic>{
            'conns': <Map<String, dynamic>>[
              <String, dynamic>{
                'loss_rate': 0.02,
                'stats': <String, dynamic>{
                  'latency_us': 14200,
                  'rx_bytes': 2048,
                  'tx_bytes': 4096,
                },
                'tunnel': <String, dynamic>{'tunnel_type': 'udp'},
              },
            ],
          },
        },
        <String, dynamic>{
          'route': <String, dynamic>{
            'ipv4_addr': '10.144.144.3/24',
            'hostname': 'relay-node',
            'cost': 2,
          },
          'peer': <String, dynamic>{
            'conns': <Map<String, dynamic>>[
              <String, dynamic>{
                'stats': <String, dynamic>{
                  'latency_us': 45000,
                  'rx_bytes': 512,
                  'tx_bytes': 256,
                },
                'tunnel': <String, dynamic>{'tunnel_type': 'tcp'},
              },
            ],
          },
        },
      ]);

      final peers = CoreStatusPoller.parsePeerListJson(payload);
      expect(peers, hasLength(2));

      expect(peers[0].ipv4, '10.144.144.2');
      expect(peers[0].hostname, 'nas-box');
      expect(peers[0].isP2p, isTrue);
      expect(peers[0].latencyMs, closeTo(14.2, 0.01));
      expect(peers[0].lossRate, closeTo(2.0, 0.01));
      expect(peers[0].rxBytes, 2048);
      expect(peers[0].txBytes, 4096);
      expect(peers[0].tunnelProto, 'udp');
      expect(peers[0].natType, 'FullCone');

      expect(peers[1].ipv4, '10.144.144.3');
      expect(peers[1].isRelay, isTrue);
      expect(peers[1].tunnelProto, 'tcp');
    });

    test('parses flat table peer JSON, multi-instance wrapper, and node info',
        () {
      final flatPeers = CoreStatusPoller.parsePeerListJson(
        jsonEncode(<Map<String, dynamic>>[
          <String, dynamic>{
            'instance_id': 'inst-1',
            'instance_name': 'etpcc',
            'result': <Map<String, dynamic>>[
              <String, dynamic>{
                'cidr': '10.126.0.5/24',
                'hostname': 'office-pc',
                'cost': 'p2p',
                'lat_ms': '8.5 ms',
                'loss_rate': '0.0%',
                'rx_bytes': '2.0 KB',
                'tx_bytes': '1.0 MB',
                'tunnel_proto': 'quic',
                'nat_type': 'Symmetric',
              },
            ],
          },
        ]),
      );

      expect(flatPeers, hasLength(1));
      expect(flatPeers.single.ipv4, '10.126.0.5');
      expect(flatPeers.single.isP2p, isTrue);
      expect(flatPeers.single.latencyMs, closeTo(8.5, 0.01));
      expect(flatPeers.single.rxBytes, 2048);
      expect(flatPeers.single.txBytes, 1024 * 1024);

      final localNode = CoreStatusPoller.parseNodeInfoJson(
        jsonEncode(<String, dynamic>{
          'virtual_ipv4': <String, dynamic>{
            'address': <String, dynamic>{'addr': 177246209}, // 10.144.144.1
            'network_length': 24,
          },
          'hostname': 'my-win64',
          'version': '2.6.4',
        }),
      );
      expect(localNode, isNotNull);
      expect(localNode!.isLocal, isTrue);
      expect(localNode.ipv4, '10.144.144.1');
      expect(localNode.hostname, 'my-win64');
    });

    test('computes real-time rxRateBps and txRateBps across polls', () async {
      var pollCount = 0;
      final poller = CoreStatusPoller(
        cliExecutor: (exe, args) async {
          if (args.contains('node')) {
            return ProcessResult(
              1,
              0,
              jsonEncode(<String, dynamic>{
                'virtual_ipv4': '10.144.144.1/24',
                'hostname': 'self-node',
              }),
              '',
            );
          }
          pollCount++;
          final rx = pollCount == 1 ? 1000 : 11000;
          final tx = pollCount == 1 ? 2000 : 7000;
          return ProcessResult(
            1,
            0,
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'cidr': '10.144.144.2/24',
                'hostname': 'peer-a',
                'cost': 'p2p',
                'rx_bytes': rx,
                'tx_bytes': tx,
              },
            ]),
            '',
          );
        },
      );

      final first = await poller.poll(
        cliPath: 'easytier-cli.exe',
        rpcPortalPort: 15888,
      );
      expect(first.virtualIpv4, '10.144.144.1');
      expect(first.rxBytes, 1000);
      expect(first.rxRateBps, 0);

      await Future<void>.delayed(const Duration(milliseconds: 50));

      final second = await poller.poll(
        cliPath: 'easytier-cli.exe',
        rpcPortalPort: 15888,
      );
      expect(second.rxBytes, 11000);
      expect(second.txBytes, 7000);
      expect(second.rxRateBps, greaterThan(0));
      expect(second.txRateBps, greaterThan(0));
    });
  });
}
