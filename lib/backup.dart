// Google Drive backup into a visible folder "All-in-One Backup" in My Drive.
// Uses the drive.file scope (the app can only see files it created).
import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

import 'store.dart';

/// Drive backup is switched off until the Google Cloud setup is done.
const kBackupEnabled = true;

class Backup {
  static final _gs = GoogleSignIn(scopes: [drive.DriveApi.driveFileScope]);
  static const folderName = 'All-in-One Backup';
  static const mainFile = 'allinone_backup.json';

  /// Turns Google's error codes into something readable.
  static String explain(Object e) {
    final t = e.toString();
    if (t.contains('ApiException: 10')) {
      return 'Google rejected this app build (error 10: signing key not registered). Install the latest build.';
    }
    if (t.contains('ApiException: 7') || t.contains('network_error')) return 'No internet connection';
    if (t.contains('ApiException: 12500')) return 'Google sign-in failed (12500). Update Google Play services and try again.';
    if (t.contains('access_denied') || t.contains('403')) {
      return 'Google refused access. Make sure you sign in with haidersohail517@gmail.com (the test user).';
    }
    return 'Backup failed: $t';
  }

  static Future<String?> signIn() async {
    final GoogleSignInAccount? acc;
    try {
      acc = await _gs.signIn();
    } catch (e) {
      throw explain(e);
    }
    if (acc != null) AppStore.I.setSetting('account', acc.email);
    return acc?.email;
  }

  static Future<void> signOut() async {
    await _gs.signOut();
    AppStore.I.setSetting('account', null);
  }

  static Future<drive.DriveApi?> _api({bool interactive = false}) async {
    var acc = _gs.currentUser ?? await _gs.signInSilently();
    if (acc == null && interactive) acc = await _gs.signIn();
    if (acc == null) return null;
    final client = await _gs.authenticatedClient();
    if (client == null) return null;
    return drive.DriveApi(client);
  }

  static Future<String> _folderId(drive.DriveApi api) async {
    final r = await api.files.list(
      q: "name='$folderName' and mimeType='application/vnd.google-apps.folder' and trashed=false",
      spaces: 'drive',
      $fields: 'files(id,name)',
    );
    if (r.files != null && r.files!.isNotEmpty) return r.files!.first.id!;
    final f = await api.files.create(drive.File()
      ..name = folderName
      ..mimeType = 'application/vnd.google-apps.folder');
    return f.id!;
  }

  static Future<drive.File?> _find(drive.DriveApi api, String folder, String name) async {
    final r = await api.files.list(
      q: "name='$name' and '$folder' in parents and trashed=false",
      spaces: 'drive',
      $fields: 'files(id,name,modifiedTime)',
    );
    return (r.files != null && r.files!.isNotEmpty) ? r.files!.first : null;
  }

  static Future<void> _put(drive.DriveApi api, String folder, String name, List<int> bytes) async {
    final media = drive.Media(Stream.value(bytes), bytes.length, contentType: 'application/json');
    final existing = await _find(api, folder, name);
    if (existing != null) {
      await api.files.update(drive.File(), existing.id!, uploadMedia: media);
    } else {
      await api.files.create(drive.File()
        ..name = name
        ..parents = [folder], uploadMedia: media);
    }
  }

  /// Upload now. Keeps one main file + one dated copy per day (last 14 days).
  static Future<String> backupNow({bool interactive = false}) async {
    final api = await _api(interactive: interactive);
    if (api == null) return 'Not signed in to Google';
    final folder = await _folderId(api);
    final bytes = utf8.encode(AppStore.I.exportJson());
    await _put(api, folder, mainFile, bytes);
    await _put(api, folder, 'allinone_${dayKey(DateTime.now())}.json', bytes);
    // prune dated copies older than 14 days
    try {
      final r = await api.files.list(
        q: "name contains 'allinone_20' and '$folder' in parents and trashed=false",
        spaces: 'drive',
        $fields: 'files(id,name)',
      );
      final cutoff = dayKey(DateTime.now().subtract(const Duration(days: 14)));
      for (final f in r.files ?? <drive.File>[]) {
        final d = f.name!.replaceAll('allinone_', '').replaceAll('.json', '');
        if (d.compareTo(cutoff) < 0) await api.files.delete(f.id!);
      }
    } catch (_) {}
    AppStore.I.setSetting('lastBackup', DateTime.now().toIso8601String());
    return 'Backed up';
  }

  /// Back up if auto-backup is on and the last backup is older than 20 hours.
  static Future<void> autoIfDue() async {
    if (!kBackupEnabled) return;
    final s = AppStore.I;
    if (s.setting<bool>('autoBackup') != true || s.settings['account'] == null) return;
    final last = s.settings['lastBackup'] as String?;
    if (last != null && DateTime.now().difference(DateTime.parse(last)).inHours < 20) return;
    try {
      await backupNow();
    } catch (_) {}
  }

  static Future<String> restore() async {
    final api = await _api(interactive: true);
    if (api == null) return 'Not signed in to Google';
    final folder = await _folderId(api);
    final f = await _find(api, folder, mainFile);
    if (f == null) return 'No backup found in "$folderName"';
    final media = await api.files.get(f.id!, downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
    final chunks = <int>[];
    await for (final c in media.stream) {
      chunks.addAll(c);
    }
    final m = jsonDecode(utf8.decode(chunks)) as Map<String, dynamic>;
    final keepLoc = {
      for (final k in ['lat', 'lng', 'locName', 'account']) k: AppStore.I.settings[k]
    };
    await AppStore.I.restoreFrom(m);
    keepLoc.forEach((k, v) => AppStore.I.settings[k] = v);
    AppStore.I.changed();
    return 'Restored backup from ${f.modifiedTime?.toLocal().toString().substring(0, 16) ?? 'Drive'}';
  }
}
