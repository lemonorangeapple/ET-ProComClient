import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/pro_models.dart';

typedef CoreProcessStarter =
    Future<Process> Function(
      String executable,
      List<String> arguments, {
      String? workingDirectory,
    });

typedef WindowsProcessTreeKiller = Future<int> Function(int pid);

class CoreProcessRunner {
  CoreProcessRunner({
    CoreProcessStarter? processStarter,
    WindowsProcessTreeKiller? windowsProcessTreeKiller,
    this._isWindowsOverride,
  }) : _processStarter = processStarter ?? _defaultStarter,
       _windowsProcessTreeKiller =
           windowsProcessTreeKiller ?? _defaultWindowsKill;

  final CoreProcessStarter _processStarter;
  final WindowsProcessTreeKiller _windowsProcessTreeKiller;
  final bool? _isWindowsOverride;

  Process? _process;
  StreamSubscription<String>? _stdoutSub;
  StreamSubscription<String>? _stderrSub;
  bool _intentionalStop = false;
  int _runGeneration = 0;

  bool get _isWindows => _isWindowsOverride ?? Platform.isWindows;
  bool get isRunning => _process != null;
  int? get pid => _process?.pid;

  static Future<Process> _defaultStarter(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) {
    return Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory,
      runInShell: false,
    );
  }

  static Future<int> _defaultWindowsKill(int pid) async {
    final result = await Process.run('taskkill', <String>[
      '/PID',
      '$pid',
      '/T',
      '/F',
    ], runInShell: false);
    return result.exitCode;
  }

  Future<void> start({
    required String executable,
    required List<String> arguments,
    required void Function(String line, {required bool isError}) onLogLine,
    required void Function(int exitCode) onUnexpectedExit,
  }) async {
    await stop();

    final generation = ++_runGeneration;
    _intentionalStop = false;

    final workingDir = p.dirname(executable);
    final process = await _processStarter(
      executable,
      arguments,
      workingDirectory: workingDir.isEmpty ? null : workingDir,
    );
    _process = process;

    _stdoutSub = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) => onLogLine(redactSecretText(line), isError: false),
          onError: (_) {},
        );

    _stderrSub = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .listen(
          (line) => onLogLine(redactSecretText(line), isError: true),
          onError: (_) {},
        );

    unawaited(
      process.exitCode.then((code) async {
        if (generation != _runGeneration) {
          return;
        }
        await _cleanupStreams();
        _process = null;
        if (!_intentionalStop) {
          onUnexpectedExit(code);
        }
      }),
    );
  }

  Future<void> stop() async {
    final process = _process;
    if (process == null) {
      await _cleanupStreams();
      return;
    }

    _intentionalStop = true;
    _runGeneration++;
    _process = null;

    try {
      process.kill();
    } catch (_) {}

    final exited = await _waitForExit(
      process,
      const Duration(milliseconds: 1500),
    );
    if (!exited) {
      if (_isWindows) {
        try {
          await _windowsProcessTreeKiller(
            process.pid,
          ).timeout(const Duration(seconds: 3));
        } catch (_) {}
      } else {
        try {
          process.kill(ProcessSignal.sigkill);
        } catch (_) {}
      }
      await _waitForExit(process, const Duration(milliseconds: 800));
    }

    await _cleanupStreams();
  }

  Future<bool> _waitForExit(Process process, Duration timeout) async {
    try {
      await process.exitCode.timeout(timeout);
      return true;
    } on TimeoutException {
      return false;
    } catch (_) {
      return true;
    }
  }

  Future<void> _cleanupStreams() async {
    final stdoutSub = _stdoutSub;
    final stderrSub = _stderrSub;
    _stdoutSub = null;
    _stderrSub = null;
    await stdoutSub?.cancel();
    await stderrSub?.cancel();
  }
}
