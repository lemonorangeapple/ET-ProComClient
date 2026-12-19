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

    test('maps all 6 OS/arch targets to official EasyTier release zip names', () {
      const cases = <(CorePlatformTarget, String, String, String)>[
        (
          CorePlatformTarget(os: CorePlatformOs.windows, arch: CoreCpuArch.x64),
          'easytier-windows-x86_64-v2.6.4.zip',
          'easytier-core.exe',
          'WinTUN',
        ),
        (
          CorePlatformTarget(
            os: CorePlatformOs.windows,
            arch: CoreCpuArch.arm64,
          ),
          'easytier-windows-arm64-v2.6.4.zip',
          'easytier-core.exe',
          'WinTUN',
        ),
        (
          CorePlatformTarget(os: CorePlatformOs.linux, arch: CoreCpuArch.x64),
          'easytier-linux-x86_64-v2.6.4.zip',
          'easytier-core',
          'TUN',
        ),
        (
          CorePlatformTarget(os: CorePlatformOs.linux, arch: CoreCpuArch.arm64),
          'easytier-linux-aarch64-v2.6.4.zip',
          'easytier-core',
          'TUN',
        ),
        (
          CorePlatformTarget(os: CorePlatformOs.macos, arch: CoreCpuArch.x64),
          'easytier-macos-x86_64-v2.6.4.zip',
          'easytier-core',
          'utun',
        ),
        (
          CorePlatformTarget(os: CorePlatformOs.macos, arch: CoreCpuArch.arm64),
          'easytier-macos-aarch64-v2.6.4.zip',
          'easytier-core',
          'utun',
        ),
      ];

      for (final (target, expectedAsset, expectedCore, expectedTun) in cases) {
        expect(target.assetFileName('2.6.4'), expectedAsset);
        expect(target.coreExecutableName, expectedCore);
        expect(target.tunDriverLabel, expectedTun);

        final manager = CoreBinaryManager(
          supportDirProvider: () async => tempDir,
          platformTargetOverride: target,
        );
        final candidates = manager.buildDownloadCandidates(
          version: 'v2.6.4',
          mirror: DownloadMirror.github,
        );
        expect(candidates, hasLength(1));
        expect(candidates.first.url.path, endsWith('/$expectedAsset'));
      }
    });

    test('parses CPU architecture from Platform.version and Windows env', () {
      expect(
        CorePlatformTarget.parseArchFromVersion('3.14.0 (stable) "linux_x64"'),
        CoreCpuArch.x64,
      );
      expect(
        CorePlatformTarget.parseArchFromVersion(
          '3.14.0 (stable) "macos_arm64"',
        ),
        CoreCpuArch.arm64,
      );
      expect(
        CorePlatformTarget.parseArchFromVersion(
          '3.14.0 (stable) "linux_aarch64"',
        ),
        CoreCpuArch.arm64,
      );
      expect(
        CorePlatformTarget.parseArchFromVersion(
          '3.14.0 (stable) "windows_x64"',
          windowsProcessorArch: 'ARM64',
        ),
        CoreCpuArch.arm64,
      );
    });

    test('runs chmod +x after Unix extraction and checks elevation via id -u',
        () async {
      final zipBytes = buildSampleZip(<String, String>{
        'easytier-linux-aarch64/easytier-core': 'CORE',
        'easytier-linux-aarch64/easytier-cli': 'CLI',
      });

      final commands = <String>[];
      final mockClient = MockClient.streaming((request, _) async {
        expect(
          request.url.path,
          endsWith('/easytier-linux-aarch64-v2.6.4.zip'),
        );
        return http.StreamedResponse(
          Stream<List<int>>.fromIterable(<List<int>>[zipBytes]),
          200,
          contentLength: zipBytes.length,
        );
      });

      final manager = CoreBinaryManager(
        supportDirProvider: () async => tempDir,
        httpClient: mockClient,
        platformTargetOverride: const CorePlatformTarget(
          os: CorePlatformOs.linux,
          arch: CoreCpuArch.arm64,
        ),
        commandExecutor: (exe, args) async {
          commands.add('$exe ${args.join(' ')}');
          if (exe == 'id') {
            return ProcessResult(1, 0, '1000\n', '');
          }
          return ProcessResult(1, 0, '', '');
        },
      );

      final resolved = await manager.downloadAndInstallCore(
        version: '2.6.4',
        mirror: DownloadMirror.github,
        onProgress: (_) {},
      );

      expect(resolved.coreExists, isTrue);
      expect(resolved.cliExists, isTrue);
      expect(resolved.wintunExists, isFalse);
      expect(
        commands,
        containsAll(<String>[
          'chmod +x ${resolved.corePath}',
          'chmod +x ${resolved.cliPath}',
        ]),
      );

      expect(await manager.checkIsElevated(), isFalse);
      expect(commands.last, 'id -u');
    });
  });
}
