import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../backup.dart';
import '../hijri.dart';
import '../location.dart';
import '../notify.dart';
import '../prayer.dart';
import '../store.dart';
import '../widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  Future<void> _run(Future<String> Function() f) async {
    setState(() => _busy = true);
    String msg;
    try {
      msg = await f();
    } catch (e) {
      msg = 'Failed: $e';
    }
    if (mounted) {
      setState(() => _busy = false);
      toast(context, msg);
    }
  }

  void _resched() => Notify.rescheduleAll();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final s = AppStore.I;
        final st = s.settings;
        final off = (st['hijriOffset'] as num).toInt();
        final last = st['lastBackup'] as String?;
        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
            if (_busy) const LinearProgressIndicator(),
            // ---------------- look ----------------
            const SectionTitle('Look'),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text((st['name'] as String?)?.isNotEmpty == true ? st['name'] as String : 'Your name'),
                  subtitle: Text('Used in the greeting', style: muted(context)),
                  onTap: () async {
                    final c = TextEditingController(text: st['name'] as String? ?? '');
                    final v = await showDialog<String>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Your name'),
                        content: TextField(controller: c, autofocus: true),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
                        ],
                      ),
                    );
                    if (v != null) s.setSetting('name', v);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Theme', style: Theme.of(context).textTheme.bodyLarge),
                    Text('Auto: bright by day, purple from 75 min before Maghrib, dark an hour after Isha',
                        style: muted(context)),
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'auto', label: Text('Auto')),
                        ButtonSegment(value: 'day', label: Text('Day')),
                        ButtonSegment(value: 'evening', label: Text('Evening')),
                        ButtonSegment(value: 'night', label: Text('Night')),
                      ],
                      selected: {st['themeMode'] as String? ?? 'auto'},
                      onSelectionChanged: (v) => s.setSetting('themeMode', v.first),
                    ),
                  ]),
                ),
              ]),
            ),
            // ---------------- prayer ----------------
            const SectionTitle('Prayer times'),
            Card(
              child: Column(children: [
                ListTile(
                  title: const Text('Calculation method'),
                  subtitle: Text(methodById(st['method'] as String).name, style: muted(context)),
                  onTap: () async {
                    final v = await showDialog<String>(
                      context: context,
                      builder: (ctx) => SimpleDialog(title: const Text('Calculation method'), children: [
                        for (final m in calcMethods)
                          SimpleDialogOption(
                            onPressed: () => Navigator.pop(ctx, m.id),
                            child: Text('${m.id == st['method'] ? '✓ ' : ''}${m.name}'),
                          ),
                      ]),
                    );
                    if (v != null) {
                      s.setSetting('method', v);
                      _resched();
                    }
                  },
                ),
                SwitchListTile(
                  title: const Text('Hanafi Asr'),
                  subtitle: Text('Off = Shafi / Maliki / Hanbali (earlier Asr)', style: muted(context)),
                  value: st['hanafi'] == true,
                  onChanged: (v) {
                    s.setSetting('hanafi', v);
                    _resched();
                  },
                ),
                ListTile(
                  title: Text(st['locName'] as String),
                  subtitle: Text('Location used for prayer times', style: muted(context)),
                  trailing: TextButton(
                      onPressed: () => _run(() async {
                            final m = await updateLocation(ask: true);
                            _resched();
                            return m;
                          }),
                      child: const Text('Update')),
                ),
                ExpansionTile(
                  title: const Text('Minute adjustments'),
                  subtitle: Text('Shift any prayer to match your masjid', style: muted(context)),
                  children: [
                    for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
                      ListTile(
                        dense: true,
                        title: Text(prayerNames[k]!),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.remove), onPressed: () => _adj(k, -1)),
                          SizedBox(width: 44, child: Center(child: Text('${_off(k)} min'))),
                          IconButton(icon: const Icon(Icons.add), onPressed: () => _adj(k, 1)),
                        ]),
                      ),
                  ],
                ),
              ]),
            ),
            // ---------------- hijri ----------------
            const SectionTitle('Hijri date'),
            Card(
              child: ListTile(
                title: Text(toHijri(DateTime.now(), offset: off).label),
                subtitle: Text('Adjust to match local moon sighting', style: muted(context)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.remove), onPressed: () => s.setSetting('hijriOffset', off - 1)),
                  Text(off > 0 ? '+$off' : '$off'),
                  IconButton(icon: const Icon(Icons.add), onPressed: () => s.setSetting('hijriOffset', off + 1)),
                ]),
              ),
            ),
            // ---------------- notifications ----------------
            const SectionTitle('Notifications'),
            Card(
              child: Column(children: [
                SwitchListTile(
                  title: const Text('Prayer time notifications'),
                  value: st['prayerNotif'] == true,
                  onChanged: (v) {
                    s.setSetting('prayerNotif', v);
                    _resched();
                  },
                ),
                SwitchListTile(
                  title: const Text('Surah Al-Kahf on Friday'),
                  subtitle: Text('20 minutes after Fajr', style: muted(context)),
                  value: st['kahf'] == true,
                  onChanged: (v) {
                    s.setSetting('kahf', v);
                    _resched();
                  },
                ),
                ListTile(
                  title: const Text('Allow notifications & exact alarms'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Notify.requestPermissions();
                    _resched();
                  },
                ),
              ]),
            ),
            // ---------------- backup ----------------
            if (kBackupEnabled) const SectionTitle('Google Drive backup'),
            if (kBackupEnabled) Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text(st['account'] as String? ?? 'Not signed in'),
                  subtitle: Text(
                      last == null
                          ? 'No backup yet'
                          : 'Last backup ${DateFormat('d MMM, h:mm a').format(DateTime.parse(last))}',
                      style: muted(context)),
                  trailing: st['account'] == null
                      ? FilledButton(
                          onPressed: () => _run(() async {
                                final e = await Backup.signIn();
                                return e == null ? 'Sign-in cancelled' : 'Signed in as $e';
                              }),
                          child: const Text('Sign in'))
                      : TextButton(
                          onPressed: () => _run(() async {
                                await Backup.signOut();
                                return 'Signed out';
                              }),
                          child: const Text('Sign out')),
                ),
                SwitchListTile(
                  title: const Text('Automatic daily backup'),
                  subtitle: Text('Backs up to "All-in-One Backup" in your Drive about once a day, when you open or leave the app',
                      style: muted(context)),
                  value: st['autoBackup'] == true,
                  onChanged: (v) => s.setSetting('autoBackup', v),
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined),
                  title: const Text('Back up now'),
                  onTap: () => _run(() => Backup.backupNow(interactive: true)),
                ),
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined),
                  title: const Text('Restore from Drive'),
                  subtitle: Text('Replaces the data on this phone with your last backup', style: muted(context)),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Restore backup?'),
                        content: const Text('Everything on this phone will be replaced by the backup from Drive.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await _run(() async {
                        final m = await Backup.restore();
                        _resched();
                        return m;
                      });
                    }
                  },
                ),
              ]),
            ),
            Padding(
              padding: EdgeInsets.all(20),
              child: Text('All-in-One · v2.0 · Books, Quran, Salah, Tasks', style: muted(context), textAlign: TextAlign.center),
            ),
          ]),
        );
      },
    );
  }

  int _off(String k) => ((AppStore.I.settings['offsets'] as Map)[k] as num?)?.toInt() ?? (k == 'dhuhr' || k == 'maghrib' ? 1 : 0);

  void _adj(String k, int d) {
    final m = Map<String, dynamic>.from(AppStore.I.settings['offsets'] as Map);
    m[k] = _off(k) + d;
    AppStore.I.setSetting('offsets', m);
    _resched();
  }
}
