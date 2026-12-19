import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/community_config.dart';
import '../models/pro_models.dart';
import '../models/terracotta_models.dart';

class SettingsStore {
  SettingsStore({
    Future<SharedPreferences> Function()? preferencesProvider,
    Future<Directory> Function()? supportDirProvider,
    Uuid? uuid,
  }) : _preferencesProvider =
           preferencesProvider ?? SharedPreferences.getInstance,
       _supportDirProvider =
           supportDirProvider ?? getApplicationSupportDirectory,
       _uuid = uuid ?? const Uuid();

  static const String _settingsKey = 'etpcc.app_settings.v1';
  static const String _communityConfigKey = 'etpcc.community_config.v1';
  static const String _proConfigKey = 'etpcc.pro_config.v1';
  static const String _terracottaConfigKey = 'etpcc.terracotta_config.v1';

  final Future<SharedPreferences> Function() _preferencesProvider;
  final Future<Directory> Function() _supportDirProvider;
  final Uuid _uuid;

  Future<Directory> getSupportDirectory() async {
    final dir = await _supportDirProvider();
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.trim().isEmpty) {
      return const AppSettings();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppSettings.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Fallback to default settings if persisted JSON is malformed.
    }
    return const AppSettings();
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<CommunityConfig> loadCommunityConfig() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_communityConfigKey);
    if (raw == null || raw.trim().isEmpty) {
      return const CommunityConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CommunityConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return CommunityConfig.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Fallback to default config.
    }
    return const CommunityConfig();
  }

  Future<void> saveCommunityConfig(CommunityConfig config) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_communityConfigKey, jsonEncode(config.toJson()));
  }

  Future<ProConfig> loadProConfig() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_proConfigKey);
    if (raw == null || raw.trim().isEmpty) {
      return const ProConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ProConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return ProConfig.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Fallback to default config.
    }
    return const ProConfig();
  }

  Future<void> saveProConfig(ProConfig config) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_proConfigKey, jsonEncode(config.toJson()));
  }

  Future<TerracottaConfig> loadTerracottaConfig() async {
    final prefs = await _preferencesProvider();
    final raw = prefs.getString(_terracottaConfigKey);
    if (raw == null || raw.trim().isEmpty) {
      return const TerracottaConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return TerracottaConfig.fromJson(decoded);
      }
      if (decoded is Map) {
        return TerracottaConfig.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
    } catch (_) {
      // Fallback to default config.
    }
    return const TerracottaConfig();
  }

  Future<void> saveTerracottaConfig(TerracottaConfig config) async {
    final prefs = await _preferencesProvider();
    await prefs.setString(_terracottaConfigKey, jsonEncode(config.toJson()));
  }

  Future<ProTokenSet?> loadProTokenSet() async {
    final dir = await getSupportDirectory();
    final file = File(p.join(dir.path, 'pro_session.json'));
    if (!file.existsSync()) {
      return null;
    }
    try {
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final tokenSet = ProTokenSet.fromJson(decoded);
        return tokenSet.accessToken.trim().isEmpty ? null : tokenSet;
      }
      if (decoded is Map) {
        final tokenSet = ProTokenSet.fromJson(
          decoded.map((k, v) => MapEntry(k.toString(), v)),
        );
        return tokenSet.accessToken.trim().isEmpty ? null : tokenSet;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveProTokenSet(ProTokenSet tokenSet) async {
    final dir = await getSupportDirectory();
    final file = File(p.join(dir.path, 'pro_session.json'));
    await file.writeAsString(jsonEncode(tokenSet.toJson()), flush: true);
  }

  Future<void> clearProTokenSet() async {
    final dir = await getSupportDirectory();
    final file = File(p.join(dir.path, 'pro_session.json'));
    if (file.existsSync()) {
      await file.delete();
    }
  }

  Future<String> loadOrCreateMachineId() async {
    final dir = await getSupportDirectory();
    final file = File(p.join(dir.path, 'machine_id'));
    if (file.existsSync()) {
      final existing = (await file.readAsString()).trim();
      if (existing.isNotEmpty) {
        return existing;
      }
    }
    final generated = _uuid.v4();
    await file.writeAsString('$generated\n', flush: true);
    return generated;
  }

  Future<String> resetMachineId() async {
    final dir = await getSupportDirectory();
    final file = File(p.join(dir.path, 'machine_id'));
    final generated = _uuid.v4();
    await file.writeAsString('$generated\n', flush: true);
    return generated;
  }
}
