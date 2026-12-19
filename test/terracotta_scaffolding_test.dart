import 'dart:typed_data';

import 'package:et_procom_client/src/models/terracotta_models.dart';
import 'package:et_procom_client/src/services/terracotta_scaffolding_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Scaffolding server and client exchange all 5 standard protocols over TCP', () async {
    final latestProfiles = <List<TerracottaPlayerProfile>>[];
    final server = TerracottaScaffoldingServer(
      mcPort: 25577,
      hostProfile: const TerracottaPlayerProfile(
        machineId: 'host-mid',
        name: 'HostPlayer',
        vendor: 'ET-ProComClient',
        kind: 'HOST',
      ),
      onProfilesChanged: latestProfiles.add,
    );

    final port = await server.start(bindPort: 0);
    final client = await TerracottaScaffoldingClient.connect('127.0.0.1', port);

    try {
      // c:ping
      expect(await client.ping(), isTrue);

      // c:protocols
      final protocols = await client.fetchProtocols();
      expect(
        protocols,
        containsAll(<String>[
          'c:ping',
          'c:protocols',
          'c:server_port',
          'c:player_ping',
          'c:player_profiles_list',
        ]),
      );

      // c:server_port
      expect(await client.fetchServerPort(), 25577);

      // c:player_ping
      await client.sendPlayerPing(
        const TerracottaPlayerProfile(
          machineId: 'guest-mid',
          name: 'Alex',
          vendor: 'TerracottaTest',
          kind: 'LOCAL',
        ),
      );

      // c:player_profiles_list
      final profiles = await client.fetchPlayerProfiles(
        localMachineId: 'guest-mid',
      );
      expect(profiles, hasLength(2));
      expect(profiles.first.name, 'HostPlayer');
      expect(profiles.first.kind, 'HOST');
      expect(profiles.last.name, 'Alex');
      expect(profiles.last.kind, 'LOCAL');
      expect(latestProfiles, isNotEmpty);

      // Unknown protocol -> status 255
      final unknownResp = await client.sendRequest(
        'x:unknown',
        body: Uint8List(0),
      );
      expect(unknownResp.status, 255);
      expect(unknownResp.isOk, isFalse);
    } finally {
      await client.close();
      await server.stop();
    }
  });

  test('MinecraftLanService parses valid LAN announcement packets', () {
    final world = MinecraftLanService.parseLanAnnouncement(
      '[MOTD]Steve - 生存世界[/MOTD][AD]51234[/AD]',
    );
    expect(world, isNotNull);
    expect(world!.port, 51234);
    expect(world.motd, 'Steve - 生存世界');

    expect(MinecraftLanService.parseLanAnnouncement('invalid packet'), isNull);
    expect(
      MinecraftLanService.parseLanAnnouncement('[MOTD]Bad[/MOTD][AD]99999[/AD]'),
      isNull,
    );
  });
}
