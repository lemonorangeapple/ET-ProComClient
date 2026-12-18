import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../models/app_settings.dart';
import '../models/pro_models.dart';

typedef CoreCommandExecutor =
    Future<ProcessResult> Function(String executable, List<String> arguments);

class CoreDownloadProgress {
  const CoreDownloadProgress({
    required this.mirrorLabel,
    required this.downloadedBytes,
    this.totalBytes,
    required this.stageMessage,
  });

  final String mirrorLabel;
  final int downloadedBytes;
  final int? totalBytes;
  final String stageMessage;

  double? get fraction {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (downloadedBytes / total).clamp(0.0, 1.0);
  }
}

class ResolvedCoreBinaries {
  const ResolvedCoreBinaries({
    required this.corePath,
    required this.cliPath,
    required this.coreDir,
    required this.coreExists,
    required this.cliExists,
    required this.wintunExists,
    required this.isCustomSource,
  });

  final String corePath;
  final String cliPath;
  final String coreDir;
  final bool coreExists;
  final bool cliExists;
  final bool wintunExists;
  final bool isCustomSource;

  bool get isReady => coreExists && cliExists;
}

class CoreDownloadCandidate {
  const CoreDownloadCandidate({required this.mirrorLabel, required this.url});

  final String mirrorLabel;
  final Uri url;
}

class CoreBinaryManager {
  CoreBinaryManager({
    required this._supportDirProvider,
    http.Client? httpClient,
    CoreCommandExecutor? commandExecutor,
    this._isWindowsOverride,
  }) : _httpClient = httpClient ?? http.Client(),
       _commandExecutor = commandExecutor ?? _defaultCommandExecutor;

  final Future<Directory> Function() _supportDirProvider;
  final http.Client _httpClient;
  final CoreCommandExecutor _commandExecutor;
  final bool? _isWindowsOverride;

  bool get _isWindows => _isWindowsOverride ?? Platform.isWindows;

  String get coreExecutableName =>
      _isWindows ? 'easytier-core.exe' : 'easytier-core';

  String get cliExecutableName =>
      _isWindows ? 'easytier-cli.exe' : 'easytier-cli';

  static Future<ProcessResult> _defaultCommandExecutor(
    String executable,
    List<String> arguments,
  ) {
    return Process.run(executable, arguments, runInShell: false);
  }

  Future<Directory> getManagedCoreDirectory() async {
    final supportDir = await _supportDirProvider();
    return Directory(p.join(supportDir.path, 'core'));
  }

  Future<ResolvedCoreBinaries> resolveBinaries(AppSettings settings) async {
    if (settings.coreBinarySource == CoreBinarySource.custom) {
      final corePath = settings.customCorePath.trim();
      final coreDir = corePath.isEmpty ? '' : p.dirname(corePath);
      var cliPath = settings.customCliPath.trim();
      if (cliPath.isEmpty && coreDir.isNotEmpty) {
        cliPath = p.join(coreDir, cliExecutableName);
      }
      final coreExists = corePath.isNotEmpty && File(corePath).existsSync();
      final cliExists = cliPath.isNotEmpty && File(cliPath).existsSync();
      final wintunExists =
          coreDir.isNotEmpty &&
          File(p.join(coreDir, 'wintun.dll')).existsSync();
      return ResolvedCoreBinaries(
        corePath: corePath,
        cliPath: cliPath,
        coreDir: coreDir,
        coreExists: coreExists,
        cliExists: cliExists,
        wintunExists: wintunExists,
        isCustomSource: true,
      );
    }

    final coreDir = (await getManagedCoreDirectory()).path;
    final corePath = p.join(coreDir, coreExecutableName);
    final cliPath = p.join(coreDir, cliExecutableName);
    return ResolvedCoreBinaries(
      corePath: corePath,
      cliPath: cliPath,
      coreDir: coreDir,
      coreExists: File(corePath).existsSync(),
      cliExists: File(cliPath).existsSync(),
      wintunExists: File(p.join(coreDir, 'wintun.dll')).existsSync(),
      isCustomSource: false,
    );
  }

  Future<String?> probeVersion(String executablePath) async {
    final trimmed = executablePath.trim();
    if (trimmed.isEmpty || !File(trimmed).existsSync()) {
      return null;
    }
    try {
      final result = await _commandExecutor(trimmed, const ['--version'])
          .timeout(const Duration(seconds: 5));
      if (result.exitCode != 0) {
        return null;
      }
      final raw = [
        result.stdout?.toString().trim() ?? '',
        result.stderr?.toString().trim() ?? '',
      ].where((s) => s.isNotEmpty).join(' ').trim();
      if (raw.isEmpty) return null;
      final match = RegExp(r'v?\d+\.\d+\.\d+(?:[-+][^\s]+)?').firstMatch(raw);
      return match != null ? normalizeVersion(match.group(0)!) : raw;
    } catch (_) {
      return null;
    }
  }

  static String normalizeVersion(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return AppSettings.fallbackCoreVersion;
    return trimmed.startsWith('v') ? trimmed : 'v$trimmed';
  }

  Future<String> resolveLatestVersion({String? consoleBaseUrl}) async {
    final consoleBase =
        (consoleBaseUrl?.trim().isNotEmpty ?? false)
            ? consoleBaseUrl!.trim().replaceFirst(RegExp(r'/+$'), '')
            : ProConfig.defaultConsoleBaseUrl;

    // 1. Try EasyTier Pro Console releases endpoint
    try {
      final resp = await _httpClient
          .get(Uri.parse('$consoleBase/api/v1/releases/latest'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          final stable = decoded['stable'];
          final raw =
              (stable is Map ? stable['version'] : null)?.toString() ??
              decoded['version']?.toString() ??
              '';
          if (raw.trim().isNotEmpty) {
            return normalizeVersion(raw);
          }
        }
      }
    } catch (_) {
      // Fall through to GitHub Releases API.
    }

    // 2. Try GitHub EasyTier Releases API
    try {
      final resp = await _httpClient
          .get(
            Uri.parse(
              'https://api.github.com/repos/EasyTier/EasyTier/releases/latest',
            ),
            headers: const {'Accept': 'application/vnd.github+json'},
          )
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          final tag = decoded['tag_name']?.toString() ?? '';
          if (tag.trim().isNotEmpty) {
            return normalizeVersion(tag);
          }
        }
      }
    } catch (_) {
      // Fall back to known stable tag.
    }

    return AppSettings.fallbackCoreVersion;
  }

  List<CoreDownloadCandidate> buildDownloadCandidates({
    required String version,
    required DownloadMirror mirror,
  }) {
    final v = normalizeVersion(version);
    final asset = 'easytier-windows-x86_64-$v.zip';
    final gitee = CoreDownloadCandidate(
      mirrorLabel: 'Gitee 镜像',
      url: Uri.parse(
        'https://gitee.com/EasyTier/EasyTier/releases/download/$v/$asset',
      ),
    );
    final ghProxy = CoreDownloadCandidate(
      mirrorLabel: 'ghfast.top 代理',
      url: Uri.parse(
        'https://ghfast.top/https://github.com/EasyTier/EasyTier/releases/download/$v/$asset',
      ),
    );
    final github = CoreDownloadCandidate(
      mirrorLabel: 'GitHub 直连',
      url: Uri.parse(
        'https://github.com/EasyTier/EasyTier/releases/download/$v/$asset',
      ),
    );

    return switch (mirror) {
      DownloadMirror.auto => <CoreDownloadCandidate>[gitee, ghProxy, github],
      DownloadMirror.gitee => <CoreDownloadCandidate>[gitee],
      DownloadMirror.ghProxy => <CoreDownloadCandidate>[ghProxy],
      DownloadMirror.github => <CoreDownloadCandidate>[github],
    };
  }

  Future<ResolvedCoreBinaries> downloadAndInstallCore({
    required String version,
    required DownloadMirror mirror,
    required void Function(CoreDownloadProgress progress) onProgress,
  }) async {
    final normalizedVersion = normalizeVersion(version);
    final coreDir = await getManagedCoreDirectory();
    if (!coreDir.existsSync()) {
      await coreDir.create(recursive: true);
    }

    final candidates = buildDownloadCandidates(
      version: normalizedVersion,
      mirror: mirror,
    );

    final tempZip = File(p.join(coreDir.path, '.download.tmp.zip'));
    final errors = <String>[];
    var downloadedFrom = '';

    try {
      for (final candidate in candidates) {
        try {
          onProgress(
            CoreDownloadProgress(
              mirrorLabel: candidate.mirrorLabel,
              downloadedBytes: 0,
              stageMessage: '正在连接 ${candidate.mirrorLabel}...',
            ),
          );
          await _streamToFile(
            candidate.url,
            tempZip,
            mirrorLabel: candidate.mirrorLabel,
            onProgress: onProgress,
          );
          downloadedFrom = candidate.mirrorLabel;
          break;
        } catch (error) {
          errors.add('${candidate.mirrorLabel}: $error');
          if (tempZip.existsSync()) {
            await tempZip.delete();
          }
        }
      }

      if (downloadedFrom.isEmpty || !tempZip.existsSync()) {
        throw StateError('内核下载失败（${errors.join('；')}）');
      }

      onProgress(
        CoreDownloadProgress(
          mirrorLabel: downloadedFrom,
          downloadedBytes: await tempZip.length(),
          totalBytes: await tempZip.length(),
          stageMessage: '正在校验并解压 Win64 内核...',
        ),
      );

      await extractZipSafely(tempZip, coreDir);

      final resolved = await resolveBinaries(
        const AppSettings(coreBinarySource: CoreBinarySource.managed),
      );
      if (!resolved.coreExists || !resolved.cliExists) {
        throw StateError(
          '解压后未找到完整内核文件（缺少 easytier-core.exe 或 easytier-cli.exe）',
        );
      }
      return resolved;
    } finally {
      if (tempZip.existsSync()) {
        try {
          await tempZip.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _streamToFile(
    Uri url,
    File targetFile, {
    required String mirrorLabel,
    required void Function(CoreDownloadProgress progress) onProgress,
  }) async {
    final request = http.Request('GET', url);
    final response = await _httpClient
        .send(request)
        .timeout(const Duration(seconds: 25));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.drain<void>();
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }

    final totalBytes = response.contentLength;
    final sink = targetFile.openWrite();
    var downloaded = 0;

    try {
      await for (final chunk in response.stream.timeout(
        const Duration(seconds: 30),
      )) {
        sink.add(chunk);
        downloaded += chunk.length;
        onProgress(
          CoreDownloadProgress(
            mirrorLabel: mirrorLabel,
            downloadedBytes: downloaded,
            totalBytes: totalBytes,
            stageMessage: '正在从 $mirrorLabel 下载 Win64 内核...',
          ),
        );
      }
      await sink.flush();
    } finally {
      await sink.close();
    }

    if (downloaded == 0) {
      throw const FormatException('下载内容为空');
    }
  }

  Future<void> extractZipSafely(File zipFile, Directory targetDir) async {
    if (!targetDir.existsSync()) {
      await targetDir.create(recursive: true);
    }

    final stagingDir = Directory(
      p.join(
        targetDir.path,
        '.staging_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await stagingDir.create(recursive: true);

    InputFileStream? inputStream;
    try {
      inputStream = InputFileStream(zipFile.path);
      final archive = ZipDecoder().decodeStream(
        inputStream,
        throwOnError: true,
      );

      final fileEntries = <ArchiveFile>[];
      for (final entry in archive.files) {
        if (!entry.isFile) continue;
        _validateZipEntryName(entry.name);
        fileEntries.add(entry);
      }

      if (fileEntries.isEmpty) {
        throw const FormatException('压缩包中没有任何文件');
      }

      final stripTopDir = _commonTopDirectory(fileEntries);
      final stagingCanonical = p.normalize(stagingDir.absolute.path);

      for (final entry in fileEntries) {
        final segments = _normalizedZipSegments(entry.name);
        final relativeSegments =
            stripTopDir != null &&
                    segments.length > 1 &&
                    segments.first == stripTopDir
                ? segments.sublist(1)
                : segments;
        if (relativeSegments.isEmpty) continue;

        final outPath = p.normalize(
          p.joinAll(<String>[stagingCanonical, ...relativeSegments]),
        );
        if (!p.isWithin(stagingCanonical, outPath)) {
          throw FormatException('压缩包包含越界路径：${entry.name}');
        }

        final outFile = File(outPath);
        await outFile.parent.create(recursive: true);
        final outputStream = OutputFileStream(outFile.path);
        try {
          entry.writeContent(outputStream);
          outputStream.flush();
        } finally {
          await outputStream.close();
        }
      }

      // Move verified files from staging into target directory.
      await for (final entity in stagingDir.list(recursive: true)) {
        if (entity is! File) continue;
        final rel = p.relative(entity.path, from: stagingDir.path);
        final dest = File(p.join(targetDir.path, rel));
        await dest.parent.create(recursive: true);
        if (dest.existsSync()) {
          await dest.delete();
        }
        await entity.copy(dest.path);
      }
    } finally {
      await inputStream?.close();
      if (stagingDir.existsSync()) {
        try {
          await stagingDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  static List<String> _normalizedZipSegments(String rawName) {
    final unified = rawName.replaceAll('\\', '/');
    return unified
        .split('/')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && s != '.')
        .toList(growable: false);
  }

  static void _validateZipEntryName(String rawName) {
    final unified = rawName.replaceAll('\\', '/');
    if (unified.startsWith('/') || RegExp(r'^[a-zA-Z]:').hasMatch(unified)) {
      throw FormatException('压缩包包含非法绝对路径：$rawName');
    }
    final segments = unified.split('/');
    if (segments.any((segment) => segment == '..')) {
      throw FormatException('压缩包包含非法目录穿越路径：$rawName');
    }
  }

  static String? _commonTopDirectory(List<ArchiveFile> files) {
    String? candidate;
    for (final file in files) {
      final segments = _normalizedZipSegments(file.name);
      if (segments.length < 2) {
        return null;
      }
      final top = segments.first;
      if (candidate == null) {
        candidate = top;
      } else if (candidate != top) {
        return null;
      }
    }
    return candidate;
  }

  Future<bool> checkIsElevated() async {
    if (!_isWindows) {
      return true;
    }
    try {
      final result = await _commandExecutor('net', const ['session'])
          .timeout(const Duration(seconds: 4));
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> relaunchAsAdministrator() async {
    if (!_isWindows) {
      return false;
    }
    final exePath = Platform.resolvedExecutable;
    final escaped = exePath.replaceAll("'", "''");
    try {
      final result = await _commandExecutor('powershell.exe', <String>[
        '-NoProfile',
        '-WindowStyle',
        'Hidden',
        '-Command',
        "Start-Process -FilePath '$escaped' -Verb RunAs",
      ]);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _httpClient.close();
  }
}
