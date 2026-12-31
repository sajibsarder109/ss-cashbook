import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Offline-first store: one JSON file, atomic write (tmp + rename),
/// settings in SharedPreferences.
class CashStore extends ChangeNotifier {
  CashData data = CashData.defaults();
  bool loaded = false;
  bool firstRun = false;
  File? _file;

  // Settings
  bool bengali = true;
  bool darkMode = false;
  String pin = '';
  int lastUpdateCheck = 0;
  int updateSnoozeUntilMs = 0;
  String updateSnoozedVersion = '';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    bengali = prefs.getBool('bengali') ?? true;
    darkMode = prefs.getBool('darkMode') ?? false;
    pin = prefs.getString('pin') ?? '';
    lastUpdateCheck = prefs.getInt('lastUpdateCheck') ?? 0;
    updateSnoozeUntilMs = prefs.getInt('updateSnoozeUntilMs') ?? 0;
    updateSnoozedVersion = prefs.getString('updateSnoozedVersion') ?? '';
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/ss_cashbook.json');
    if (await _file!.exists()) {
      try {
        data = CashData.fromJson(
            jsonDecode(await _file!.readAsString()) as Map);
      } catch (_) {
        // Corrupt file: keep a copy, start from defaults rather than crash.
        try {
          await _file!.copy('${_file!.path}.bak');
        } catch (_) {}
        data = CashData.defaults();
      }
    } else {
      firstRun = true;
      data = CashData.defaults();
    }
    // Auto-generate due recurring bills on open.
    if (generateRecurring(data, DateTime.now()) > 0) {
      await _persist();
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    final f = _file;
    if (f == null) return;
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
    await tmp.rename(f.path);
  }

  /// Mutate + persist + notify.
  Future<void> update(void Function() fn) async {
    fn();
    notifyListeners();
    await _persist();
  }

  Future<void> saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bengali', bengali);
    await prefs.setBool('darkMode', darkMode);
    await prefs.setString('pin', pin);
    await prefs.setInt('lastUpdateCheck', lastUpdateCheck);
    await prefs.setInt('updateSnoozeUntilMs', updateSnoozeUntilMs);
    await prefs.setString('updateSnoozedVersion', updateSnoozedVersion);
    notifyListeners();
  }

  String exportJson() =>
      const JsonEncoder.withIndent('  ').convert(data.toJson());

  Future<void> importJson(String text) async {
    final parsed = CashData.fromJson(jsonDecode(text) as Map);
    data = parsed;
    notifyListeners();
    await _persist();
  }
}
