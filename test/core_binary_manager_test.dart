import 'dart:io';

import 'package:archive/archive.dart';
import 'package:et_procom_client/src/models/app_settings.dart';
import 'package:et_procom_client/src/services/core_binary_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('etpcc_bin_test_');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  List<int> buildSampleZip(Map<String, String> entries) {
    final archive = Archive();
    for (final entry in entries.entries) {
      final bytes = entry.value.codeUnits;
      archive.addFile(ArchiveFile(entry.key, bytes.length, bytes));
    }
    return ZipEncoder().encode(archive);
  }

  group('CoreBinaryManager download & extraction', () {
    test('falls back across mirrors and flattens top directory on extract',
        () async {
      final zipBytes = buildSampleZip(<String, String>{
        'easytier-windows-x86_64/easytier-core.exe': 'CORE',
        'easytier-windows-x86_64/easytier-cli.exe': 'CLI',
        'easytier-windows-x86_64/wintun.dll': 'WINTUN',
      });

      final requestedHosts = <String>[];
      final mockClient = MockClient.streaming((request, _) async {
        requestedHosts.add(request.url.host);
        if (request.url.host == 'gitee.com') {
          return http.StreamedResponse(
            const Stream<List<int>>.empty(),
            500,
          );
        }
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable(<List<int>>[zipBytes]),
          200,
          contentLength: zipBytes.length,
        );
      });

      final manager = CoreBinaryManager(
        supportDirProvider: () async => tempDir,
        httpClient: mockClient,
        isWindowsOverride: true,
      );

      final stages = <String>[];
      final resolved = await manager.downloadAndInstallCore(
        version: '2.6.4',
        mirror: DownloadMirror.auto,
        onProgress: (progress) => stages.add(progress.stageMessage),
      );

      expect(requestedHosts, <String>['gitee.com', 'ghfast.top']);
      expect(resolved.coreExists, isTrue);
      expect(resolved.cliExists, isTrue);
      expect(resolved.wintunExists, isTrue);
      expect(
        File(p.join(tempDir.path, 'core', 'easytier-core.exe'))
            .readAsStringSync(),
        'CORE',
      );
      expect(stages, isNotEmpty);
    });

    test('rejects zip-slip traversal and absolute path entries', () async {
      final traversalZip = File(p.join(tempDir.path, 'bad_traversal.zip'));
      await traversalZip.writeAsBytes(
        buildSampleZip(<String, String>{'../evil.txt': 'bad'}),
      );

      final absZip = File(p.join(tempDir.path, 'bad_abs.zip'));
      await absZip.writeAsBytes(
        buildSampleZip(<String, String>{'/etc/passwd': 'bad'}),
      );

      final manager = CoreBinaryManager(
        supportDirProvider: () async => tempDir,
        isWindowsOverride: true,
      );

      final outDir = Directory(p.join(tempDir.path, 'out'));
      await expectLater(
        () => manager.extractZipSafely(traversalZip, outDir),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        () => manager.extractZipSafely(absZip, outDir),
        throwsA(isA<FormatException>()),
      );
      expect(File(p.join(tempDir.path, 'evil.txt')).existsSync(), isFalse);
    });

    test('resolves sibling easytier-cli.exe in custom binary mode', () async {
      final customDir = Directory(p.join(tempDir.path, 'custom_et'));
      await customDir.create(recursive: true);
      final coreFile = File(p.join(customDir.path, 'easytier-core.exe'))
        ..writeAsStringSync('core');
      final cliFile = File(p.join(customDir.path, 'easytier-cli.exe'))
        ..writeAsStringSync('cli');

      final manager = CoreBinaryManager(
        supportDirProvider: () async => tempDir,
        isWindowsOverride: true,
      );

      final resolved = await manager.resolveBinaries(
        AppSettings(
          coreBinarySource: CoreBinarySource.custom,
          customCorePath: coreFile.path,
          customCliPath: '',
        ),
      );
      expect(resolved.isCustomSource, isTrue);
      expect(resolved.corePath, coreFile.path);
      expect(resolved.cliPath, cliFile.path);
      expect(resolved.isReady, isTrue);
    });
  });
}
