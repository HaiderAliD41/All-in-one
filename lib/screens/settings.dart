import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../backup.dart';
import '../hijri.dart';
import '../location.dart';
import '../notify.dart';
import '../prayer.dart';
import '../store.dart';
import '../ui.dart';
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
      msg = e is String ? e : Backup.explain(e);
    }
    if (mounted) {
      setState(() => _busy = false);
      toast(context, msg);
    }
  }

  void _resched() => Notify.rescheduleAll();

  Future<void> _editName(Map st) async {
    final c = TextEditingController(text: st['name'] as String? ?? '');
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (v != null) AppStore.I.setSetting('name', v);
  }

  Future<void> _pickMethod(Map st) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('Calculation method', style: Theme.of(ctx).textTheme.titleLarge),
          ),
          GroupSection(children: [
            for (final m in calcMethods)
              SettingsTile(
                title: m.name,
                chevron: false,
                trailing: m.id == st['method'] ? Icon(CupertinoIcons.checkmark_alt, color: Pal.of(ctx).primary) : null,
                onTap: () => Navigator.pop(ctx, m.id),
              ),
          ]),
        ]),
      ),
    );
    if (v != null) {
      AppStore.I.setSetting('method', v);
      _resched();
    }
  }

  Future<void> _restore() async {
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
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppStore.I,
      builder: (context, _) {
        final s = AppStore.I;
        final st = s.settings;
        final p = Pal.of(context);
        final off = (st['hijriOffset'] as num).toInt();
        final last = st['lastBackup'] as String?;
        final name = (st['name'] as String?)?.isNotEmpty == true ? st['name'] as String : 'Your name';
        return Scaffold(
          body: LargeTitlePage(title: 'Settings', tabRoot: false, children: [
            if (_busy) const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: LinearProgressIndicator()),
            // profile card
            GroupSection(children: [
              InkWell(
                onTap: () => _editName(st),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [p.primary, p.accent], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      ),
                      alignment: Alignment.center,
                      child: Text(name.characters.first.toUpperCase(),
                          style: const TextStyle(fontFamily: 'InterDisplay', fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(st['account'] as String? ?? 'Name used in your greeting', style: muted(context)),
                      ]),
                    ),
                    Icon(CupertinoIcons.chevron_forward, size: 17, color: p.muted),
                  ]),
                ),
              ),
            ]),
            // ---------------- look ----------------
            GroupSection(
              header: 'Appearance',
              footer: 'Auto: bright by day, purple from 75 min before Maghrib, dark an hour after Isha.',
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: CupertinoSlidingSegmentedControl<String>(
                      groupValue: st['themeMode'] as String? ?? 'auto',
                      backgroundColor: p.surfaceHi,
                      thumbColor: p.isLight ? Colors.white : p.faint,
                      padding: const EdgeInsets.all(3),
                      children: {
                        for (final e in const {'auto': 'Auto', 'day': 'Day', 'evening': 'Evening', 'night': 'Night'}.entries)
                          e.key: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(e.value, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 14)),
                          ),
                      },
                      onValueChanged: (v) {
                        if (v != null) s.setSetting('themeMode', v);
                      },
                    ),
                  ),
                ),
              ],
            ),
            // ---------------- prayer ----------------
            GroupSection(header: 'Prayer times', children: [
              SettingsTile(
                icon: CupertinoIcons.compass,
                color: const Color(0xFF34C759),
                title: 'Calculation method',
                subtitle: methodById(st['method'] as String).name,
                onTap: () => _pickMethod(st),
              ),
              SwitchTile(
                icon: CupertinoIcons.sun_haze,
                color: const Color(0xFFFF9500),
                title: 'Hanafi Asr',
                subtitle: 'Off = Shafi / Maliki / Hanbali',
                value: st['hanafi'] == true,
                onChanged: (v) {
                  s.setSetting('hanafi', v);
                  _resched();
                },
              ),
              SettingsTile(
                icon: CupertinoIcons.location_fill,
                color: const Color(0xFF007AFF),
                title: st['locName'] as String,
                subtitle: 'Tap to update from GPS',
                onTap: () => _run(() async {
                  final m = await updateLocation(ask: true);
                  _resched();
                  return m;
                }),
              ),
            ]),
            GroupSection(
              header: "Jumu'ah",
              footer: 'On Fridays Zuhr shows as Jumu\'ah. The reminder comes 45 minutes before the khutbah.',
              children: [
                SettingsTile(
                  icon: CupertinoIcons.building_2_fill,
                  color: const Color(0xFF0A8C6C),
                  title: 'Khutbah time',
                  value: (st['jumuahTime'] as String?) ?? '13:30',
                  onTap: () async {
                    final p0 = ((st['jumuahTime'] as String?) ?? '13:30').split(':');
                    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(p0[0]), minute: int.parse(p0[1])));
                    if (t != null) {
                      s.setSetting('jumuahTime', '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                      _resched();
                    }
                  },
                ),
                SwitchTile(
                  icon: CupertinoIcons.bell_fill,
                  color: const Color(0xFFFF9500),
                  title: "Jumu'ah reminder",
                  value: st['jumuahRemind'] != false,
                  onChanged: (v) {
                    s.setSetting('jumuahRemind', v);
                    _resched();
                  },
                ),
              ],
            ),
            GroupSection(footer: 'After you mark a prayer, asks which sunnah, nafl and witr you prayed with it.', children: [
              SwitchTile(
                icon: CupertinoIcons.checkmark_seal_fill,
                color: const Color(0xFFAF52DE),
                title: 'Ask about sunnah & nafl',
                value: st['askSunnah'] != false,
                onChanged: (v) => s.setSetting('askSunnah', v),
              ),
            ]),
            GroupSection(header: 'Minute adjustments', footer: 'Shift any prayer to match your masjid.', children: [
              for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
                SettingsTile(
                  title: prayerNames[k]!,
                  chevron: false,
                  trailing: Stepper2(
                    label: '${_off(k) > 0 ? '+' : ''}${_off(k)} min',
                    onMinus: () => _adj(k, -1),
                    onPlus: () => _adj(k, 1),
                  ),
                ),
            ]),
            // ---------------- hijri ----------------
            GroupSection(header: 'Hijri date', footer: 'Adjust to match local moon sighting.', children: [
              SettingsTile(
                icon: CupertinoIcons.moon_fill,
                color: const Color(0xFF5856D6),
                title: toHijri(DateTime.now(), offset: off).label,
                chevron: false,
                trailing: Stepper2(
                  label: off > 0 ? '+$off' : '$off',
                  onMinus: () => s.setSetting('hijriOffset', off - 1),
                  onPlus: () => s.setSetting('hijriOffset', off + 1),
                ),
              ),
            ]),
            // ---------------- notifications ----------------
            GroupSection(header: 'Notifications', children: [
              SwitchTile(
                icon: CupertinoIcons.bell_fill,
                color: const Color(0xFFFF3B30),
                title: 'Prayer times',
                value: st['prayerNotif'] == true,
                onChanged: (v) {
                  s.setSetting('prayerNotif', v);
                  _resched();
                },
              ),
              SwitchTile(
                icon: CupertinoIcons.book_fill,
                color: const Color(0xFF30B0C7),
                title: 'Surah Al-Kahf on Friday',
                subtitle: '20 minutes after Fajr',
                value: st['kahf'] == true,
                onChanged: (v) {
                  s.setSetting('kahf', v);
                  _resched();
                },
              ),
              SwitchTile(
                icon: CupertinoIcons.sparkles,
                color: const Color(0xFFE0A526),
                title: 'Adhkar reminders',
                subtitle: '30 min after Fajr and Asr, if not done',
                value: st['adhkarNotif'] != false,
                onChanged: (v) {
                  s.setSetting('adhkarNotif', v);
                  _resched();
                },
              ),
              SettingsTile(
                icon: CupertinoIcons.alarm_fill,
                color: const Color(0xFF8E8E93),
                title: 'Allow notifications & alarms',
                onTap: () async {
                  await Notify.requestPermissions();
                  _resched();
                },
              ),
            ]),
            // ---------------- backup ----------------
            if (kBackupEnabled)
              GroupSection(
                header: 'Google Drive backup',
                footer: 'Backs up to "All-in-One Backup" in your Drive about once a day, when you open or leave the app.',
                children: [
                  SettingsTile(
                    icon: CupertinoIcons.person_crop_circle_fill,
                    color: const Color(0xFF007AFF),
                    title: st['account'] as String? ?? 'Not signed in',
                    subtitle: last == null ? 'No backup yet' : 'Last backup ${DateFormat('d MMM, h:mm a').format(DateTime.parse(last))}',
                    chevron: false,
                    trailing: TextButton(
                      onPressed: () => _run(() async {
                        if (st['account'] == null) {
                          final e = await Backup.signIn();
                          return e == null ? 'Sign-in cancelled' : 'Signed in as $e';
                        }
                        await Backup.signOut();
                        return 'Signed out';
                      }),
                      child: Text(st['account'] == null ? 'Sign in' : 'Sign out'),
                    ),
                  ),
                  SwitchTile(
                    icon: CupertinoIcons.arrow_2_circlepath,
                    color: const Color(0xFF34C759),
                    title: 'Automatic daily backup',
                    value: st['autoBackup'] == true,
                    onChanged: (v) => s.setSetting('autoBackup', v),
                  ),
                  SettingsTile(
                    icon: CupertinoIcons.cloud_upload_fill,
                    color: const Color(0xFF5AC8FA),
                    title: 'Back up now',
                    onTap: () => _run(() => Backup.backupNow(interactive: true)),
                  ),
                  SettingsTile(
                    icon: CupertinoIcons.cloud_download_fill,
                    color: const Color(0xFFFF9500),
                    title: 'Restore from Drive',
                    subtitle: 'Replaces the data on this phone',
                    onTap: _restore,
                  ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Column(children: [
                ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset('assets/brand/icon.png', width: 56, height: 56)),
                const SizedBox(height: 10),
                Text('Sukoon', style: Theme.of(context).textTheme.titleLarge),
                Text('Version 3.3', style: muted(context)),
              ]),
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
