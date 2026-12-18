import 'dart:convert';

import 'package:et_procom_client/src/models/pro_models.dart';
import 'package:et_procom_client/src/services/pro_console_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const baseUrl = 'https://api.console.easytier.net';

  ProTokenSet makeTokenSet({
    String accessToken = 'acc-1',
    String? refreshToken = 'ref-1',
    int expiresIn = 3600,
    DateTime? obtainedAt,
  }) {
    return ProTokenSet(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresIn: expiresIn,
      obtainedAt: obtainedAt ?? DateTime.now().toUtc(),
    );
  }

  group('ProConsoleClient OAuth device flow & refresh', () {
    test(
      'startDeviceAuth posts form-urlencoded body and strips cancelToken',
      () async {
        final mock = MockClient((request) async {
          expect(request.url.toString(), '$baseUrl/api/v1/auth/device');
          expect(request.method, 'POST');
          expect(
            request.headers['content-type'],
            contains('application/x-www-form-urlencoded'),
          );
          expect(request.bodyFields['scope'], 'openid profile email');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'device_code': 'dev-123',
              'user_code': 'ABCD-EFGH',
              'verification_uri': 'https://console.easytier.net/device?cancelToken=xyz',
              'verification_uri_complete':
                  'https://console.easytier.net/device?user_code=ABCD-EFGH',
              'expires_in': 600,
              'interval': 5,
            }),
            200,
          );
        });

        final client = ProConsoleClient(httpClient: mock);
        final prompt = await client.startDeviceAuth(baseUrl);
        expect(prompt.deviceCode, 'dev-123');
        expect(prompt.userCode, 'ABCD-EFGH');
        expect(prompt.verificationUri, 'https://console.easytier.net/device');
        expect(
          prompt.verificationUriComplete,
          'https://console.easytier.net/device?user_code=ABCD-EFGH',
        );
      },
    );

    test('pollDeviceAuthToken handles pending, slow_down, errors, and success',
        () async {
      var step = 0;
      final mock = MockClient((request) async {
        expect(request.url.toString(), '$baseUrl/api/v1/auth/device/token');
        step++;
        if (step == 1) {
          return http.Response(
            jsonEncode(<String, dynamic>{'error': 'authorization_pending'}),
            400,
          );
        }
        if (step == 2) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'error': 'slow_down',
              'interval': 10,
            }),
            400,
          );
        }
        if (step == 3) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'access_token': 'acc-new',
              'refresh_token': 'ref-new',
              'expires_in': 3600,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{'error': 'expired_token'}),
          400,
        );
      });

      final client = ProConsoleClient(httpClient: mock);
      final r1 = await client.pollDeviceAuthToken(baseUrl, 'dev-123');
      expect(r1.status, DeviceAuthPollStatus.pending);

      final r2 = await client.pollDeviceAuthToken(baseUrl, 'dev-123');
      expect(r2.status, DeviceAuthPollStatus.slowDown);
      expect(r2.intervalDelta, 10);

      final r3 = await client.pollDeviceAuthToken(baseUrl, 'dev-123');
      expect(r3.status, DeviceAuthPollStatus.completed);
      expect(r3.tokenSet?.accessToken, 'acc-new');

      await expectLater(
        () => client.pollDeviceAuthToken(baseUrl, 'dev-123'),
        throwsA(isA<ProAuthException>()),
      );
    });

    test('refreshToken rotates token and handles invalid_grant expiry',
        () async {
      ProTokenSet? savedToken;
      var expiredCalled = false;

      var mode = 'rotate';
      final mock = MockClient((request) async {
        expect(request.url.toString(), '$baseUrl/api/v1/auth/device/refresh');
        if (mode == 'rotate') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'access_token': 'acc-rotated',
              'refresh_token': 'ref-rotated',
              'expires_in': 7200,
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{'error': 'invalid_grant'}),
          400,
        );
      });

      final client = ProConsoleClient(
        httpClient: mock,
        onTokenRefreshed: (t) async => savedToken = t,
        onSessionExpired: () async => expiredCalled = true,
      );

      final updated = await client.refreshToken(baseUrl, makeTokenSet());
      expect(updated.accessToken, 'acc-rotated');
      expect(updated.refreshToken, 'ref-rotated');
      expect(savedToken?.accessToken, 'acc-rotated');

      mode = 'invalid';
      await expectLater(
        () => client.refreshToken(baseUrl, updated),
        throwsA(isA<ProSessionExpiredException>()),
      );
      expect(expiredCalled, isTrue);
    });

    test('fetchNetworks automatically refreshes on 401 and retries once',
        () async {
      var networkCalls = 0;
      final mock = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/device/refresh') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'access_token': 'acc-2',
              'refresh_token': 'ref-2',
              'expires_in': 3600,
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/tenants/ws-1/networks') {
          networkCalls++;
          if (request.headers['Authorization'] == 'Bearer acc-1') {
            return http.Response('unauthorized', 401);
          }
          expect(request.headers['Authorization'], 'Bearer acc-2');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'items': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'net-1',
                  'name': 'Prod Mesh',
                  'network_name': 'prod_mesh_rt',
                  'ipv4_cidr': '10.126.0.0/24',
                },
              ],
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final client = ProConsoleClient(httpClient: mock);
      final nets = await client.fetchNetworks(baseUrl, makeTokenSet(), 'ws-1');
      expect(networkCalls, 2);
      expect(nets, hasLength(1));
      expect(nets.first.name, 'Prod Mesh');
      expect(nets.first.effectiveInstanceName, 'prod_mesh_rt');
    });
  });

  group('ProConsoleClient bootstrap, devices & node attach/detach', () {
    test('prepareCoreBootstrap creates Desktop Auto Key when absent', () async {
      var createdPayload = <String, dynamic>{};
      final mock = MockClient((request) async {
        if (request.url.path == '/api/v1/releases/latest') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'stable': <String, dynamic>{'version': '2.6.4'},
              'web_config_server_url': 'tcp://et-web.console.easytier.net:22020',
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/tenants/ws-1/device-enrollment-keys' &&
            request.method == 'GET') {
          return http.Response(jsonEncode(<dynamic>[]), 200);
        }
        if (request.url.path == '/api/v1/tenants/ws-1/device-enrollment-keys' &&
            request.method == 'POST') {
          expect(request.headers['content-type'], contains('application/json'));
          createdPayload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'bootstrap_token': 'boot-secret-token',
              'enrollment_key': <String, dynamic>{'id': 'key-99'},
            }),
            200,
          );
        }
        return http.Response('unexpected', 500);
      });

      final client = ProConsoleClient(httpClient: mock);
      final bootstrap = await client.prepareCoreBootstrap(
        baseUrl,
        makeTokenSet(),
        workspaceId: 'ws-1',
      );
      expect(createdPayload['display_name'], 'Desktop Auto Key');
      expect(createdPayload['reusable'], isTrue);
      expect(createdPayload['pre_approved'], isTrue);
      expect(bootstrap.version, 'v2.6.4');
      expect(bootstrap.bootstrapToken, 'boot-secret-token');
      expect(bootstrap.enrollmentKeyId, 'key-99');
    });

    test('fetchCurrentUser, fetchDevices, attachDeviceToNetwork & removeNode',
        () async {
      String? attachedBody;
      var removedCalled = false;

      final mock = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/me') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode(<String, dynamic>{
                'user': <String, dynamic>{
                  'id': 'u-1',
                  'email': 'demo@example.com',
                  'display_name': 'Demo User',
                },
                'tenants': <Map<String, dynamic>>[
                  <String, dynamic>{'id': 'ws-1', 'name': '个人空间'},
                ],
              }),
            ),
            200,
          );
        }
        if (request.url.path == '/api/v1/tenants/ws-1/devices') {
          return http.Response(
            jsonEncode(<Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'dev-1',
                'machine_id': 'machine-abc',
                'hostname': 'win-pc',
                'approval_state': 'approved',
                'connectivity_state': 'online',
              },
            ]),
            200,
          );
        }
        if (request.url.path == '/api/v1/tenants/ws-1/networks/net-1/nodes' &&
            request.method == 'POST') {
          attachedBody = request.body;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'node': <String, dynamic>{'id': 'node-77'},
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/tenants/ws-1/nodes/node-77/remove' &&
            request.method == 'POST') {
          removedCalled = true;
          return http.Response('{}', 200);
        }
        return http.Response('not found', 404);
      });

      final client = ProConsoleClient(httpClient: mock);
      final tokenSet = makeTokenSet();

      final user = await client.fetchCurrentUser(baseUrl, tokenSet);
      expect(user.displayLabel, 'Demo User');
      expect(user.workspaces.single.id, 'ws-1');

      final devices = await client.fetchDevices(baseUrl, tokenSet, 'ws-1');
      expect(devices.single.machineId, 'machine-abc');
      expect(devices.single.approved, isTrue);

      final nodeId = await client.attachDeviceToNetwork(
        baseUrl,
        tokenSet,
        workspaceId: 'ws-1',
        networkId: 'net-1',
        deviceId: 'dev-1',
      );
      expect(nodeId, 'node-77');
      expect(jsonDecode(attachedBody!), <String, dynamic>{
        'device_id': 'dev-1',
      });

      await client.removeNetworkNode(
        baseUrl,
        tokenSet,
        workspaceId: 'ws-1',
        nodeId: 'node-77',
      );
      expect(removedCalled, isTrue);
    });
  });
}
