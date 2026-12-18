// Morning and evening adhkar, and tasbih counting.
// Quranic adhkar take their Arabic from the built-in Quran text.
import 'store.dart';

class Dhikr {
  final String ar; // empty when taken from the Quran (see [keys])
  final String en;
  final int count;
  final String ref;
  final String title;
  final List<String> keys; // Quran ayah keys, e.g. ['2:255']
  const Dhikr(this.title, this.ar, this.en, this.count, this.ref, {this.keys = const []});
}

List<String> _range(int s, int from, int to) => [for (var v = from; v <= to; v++) '$s:$v'];

final morningAdhkar = <Dhikr>[
  const Dhikr('Ayat al-Kursi', '', 'Whoever recites it in the morning is protected until evening.', 1, 'Hakim 1/562; Quran 2:255',
      keys: ['2:255']),
  Dhikr('Al-Ikhlas', '', 'Recite the three Quls three times morning and evening; they suffice you against everything.', 3,
      'Abu Dawud 5082, Tirmidhi 3575', keys: _range(112, 1, 4)),
  Dhikr('Al-Falaq', '', 'Seeking refuge in the Lord of daybreak.', 3, 'Abu Dawud 5082', keys: _range(113, 1, 5)),
  Dhikr('An-Nas', '', 'Seeking refuge in the Lord of mankind.', 3, 'Abu Dawud 5082', keys: _range(114, 1, 6)),
  const Dhikr(
      'Morning by You',
      'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ',
      'O Allah, by You we enter the morning and by You we enter the evening, by You we live and by You we die, and to You is the resurrection.',
      1,
      'Tirmidhi 3391'),
  const Dhikr(
      'Sayyid al-Istighfar',
      'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَٰهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَىٰ عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
      'The master of seeking forgiveness. Whoever says it in the day with certainty and dies before evening is of the people of Jannah.',
      1,
      'Bukhari 6306'),
  const Dhikr(
      'Protection by His name',
      'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
      'In the name of Allah, with whose name nothing on earth or in heaven can harm, and He is the All-Hearing, All-Knowing. Nothing will harm him who says it three times.',
      3,
      'Abu Dawud 5088, Tirmidhi 3388'),
  const Dhikr(
      'Pleased with Allah',
      'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا',
      'I am pleased with Allah as my Lord, Islam as my religion and Muhammad ﷺ as my Prophet.',
      3,
      'Abu Dawud 5072'),
  const Dhikr(
      'Allah is sufficient for me',
      'حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ',
      'Allah is sufficient for me; there is no god but Him. In Him I trust, and He is Lord of the mighty Throne.',
      7,
      'Abu Dawud 5081; Quran 9:129'),
  const Dhikr(
      'O Ever-Living',
      'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ، وَلَا تَكِلْنِي إِلَىٰ نَفْسِي طَرْفَةَ عَيْنٍ',
      'O Ever-Living, O Sustainer, by Your mercy I seek help. Set right all my affairs and do not leave me to myself even for the blink of an eye.',
      1,
      'Nasa\'i al-Kubra, Hakim'),
  const Dhikr(
      'Tahleel',
      'لَا إِلَٰهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَىٰ كُلِّ شَيْءٍ قَدِيرٌ',
      'None has the right to be worshipped but Allah alone, without partner. His is the dominion and His is the praise, and He is able to do all things.',
      10,
      'Bukhari 3293 (100 times), Ahmad (10 times)'),
  const Dhikr('SubhanAllah wa bihamdihi', 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      'Glory be to Allah and praise be to Him. Whoever says it 100 times morning and evening, none brings better on the Day of Resurrection.', 100,
      'Muslim 2692'),
  const Dhikr('Istighfar', 'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
      'I seek Allah\'s forgiveness and repent to Him. The Prophet ﷺ sought forgiveness a hundred times a day.', 100, 'Muslim 2702'),
];

final eveningAdhkar = <Dhikr>[
  const Dhikr('Ayat al-Kursi', '', 'Whoever recites it in the evening is protected until morning.', 1, 'Hakim 1/562; Quran 2:255',
      keys: ['2:255']),
  Dhikr('Last two ayahs of Al-Baqarah', '', 'Whoever recites them at night, they suffice him.', 1, 'Bukhari 5009',
      keys: _range(2, 285, 286)),
  Dhikr('Al-Ikhlas', '', 'Recite the three Quls three times morning and evening; they suffice you against everything.', 3,
      'Abu Dawud 5082, Tirmidhi 3575', keys: _range(112, 1, 4)),
  Dhikr('Al-Falaq', '', 'Seeking refuge in the Lord of daybreak.', 3, 'Abu Dawud 5082', keys: _range(113, 1, 5)),
  Dhikr('An-Nas', '', 'Seeking refuge in the Lord of mankind.', 3, 'Abu Dawud 5082', keys: _range(114, 1, 6)),
  const Dhikr(
      'Evening by You',
      'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ',
      'O Allah, by You we enter the evening and by You we enter the morning, by You we live and by You we die, and to You is the return.',
      1,
      'Tirmidhi 3391'),
  const Dhikr(
      'Sayyid al-Istighfar',
      'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَٰهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَىٰ عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
      'Whoever says it at night with certainty and dies before morning is of the people of Jannah.',
      1,
      'Bukhari 6306'),
  const Dhikr(
      'Refuge in His perfect words',
      'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
      'I seek refuge in the perfect words of Allah from the evil of what He has created.',
      3,
      'Muslim 2709'),
  const Dhikr(
      'Protection by His name',
      'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
      'In the name of Allah, with whose name nothing on earth or in heaven can harm, and He is the All-Hearing, All-Knowing.',
      3,
      'Abu Dawud 5088, Tirmidhi 3388'),
  const Dhikr(
      'Pleased with Allah',
      'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا',
      'I am pleased with Allah as my Lord, Islam as my religion and Muhammad ﷺ as my Prophet.',
      3,
      'Abu Dawud 5072'),
  const Dhikr(
      'Allah is sufficient for me',
      'حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ',
      'Allah is sufficient for me; there is no god but Him. In Him I trust, and He is Lord of the mighty Throne.',
      7,
      'Abu Dawud 5081; Quran 9:129'),
  const Dhikr('SubhanAllah wa bihamdihi', 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ', 'Glory be to Allah and praise be to Him.', 100, 'Muslim 2692'),
];

/// Tasbih phrases.
const tasbihPhrases = <(String, String)>[
  ('SubhanAllah', 'سُبْحَانَ اللَّهِ'),
  ('Alhamdulillah', 'الْحَمْدُ لِلَّهِ'),
  ('Allahu Akbar', 'اللَّهُ أَكْبَرُ'),
  ('La ilaha illallah', 'لَا إِلَٰهَ إِلَّا اللَّهُ'),
  ('Astaghfirullah', 'أَسْتَغْفِرُ اللَّهَ'),
  ('Salawat', 'اللَّهُمَّ صَلِّ عَلَىٰ مُحَمَّدٍ'),
  ('SubhanAllah wa bihamdihi', 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'),
];

class Adhkar {
  static Map<String, dynamic> get _a {
    final d = AppStore.I.data;
    final a = (d['adhkar'] ??= <String, dynamic>{}) as Map<String, dynamic>;
    a.putIfAbsent('days', () => <String, dynamic>{});
    a.putIfAbsent('tasbih', () => <String, dynamic>{'total': 0, 'days': <String, dynamic>{}, 'phrase': 0, 'target': 33});
    return a;
  }

  static Map<String, dynamic> _day(DateTime d) =>
      ((_a['days'] as Map<String, dynamic>)[dayKey(d)] ??= <String, dynamic>{}) as Map<String, dynamic>;

  static Map _peekDay(DateTime d) => ((_a['days'] as Map)[dayKey(d)] as Map?) ?? const {};

  /// set: 'm' morning or 'e' evening
  static bool done(DateTime d, String set) => _peekDay(d)[set] == true;

  static int progress(DateTime d, String set, int i) => ((_peekDay(d)['$set$i']) as num?)?.toInt() ?? 0;

  static void tap(DateTime d, String set, int i, int max, int total) {
    final day = _day(d);
    final c = (((day['$set$i']) as num?)?.toInt() ?? 0);
    if (c >= max) return;
    day['$set$i'] = c + 1;
    _check(day, set);
    AppStore.I.changed();
  }

  static void complete(DateTime d, String set, int i, int max) {
    final day = _day(d);
    day['$set$i'] = max;
    _check(day, set);
    AppStore.I.changed();
  }

  /// All items complete → the set is done.
  static void _check(Map<String, dynamic> day, String set) {
    final list = set == 'm' ? morningAdhkar : eveningAdhkar;
    for (var k = 0; k < list.length; k++) {
      if ((((day['$set$k']) as num?)?.toInt() ?? 0) < list[k].count) return;
    }
    day[set] = true;
  }

  static void setDone(DateTime d, String set, bool v) {
    _day(d)[set] = v;
    AppStore.I.changed();
  }

  static void reset(DateTime d, String set) {
    final day = _day(d);
    day.removeWhere((k, _) => k.startsWith(set));
    AppStore.I.changed();
  }

  /// Days in a row with both morning and evening adhkar done.
  static int streak() {
    var d = DateTime.now();
    if (!(done(d, 'm') && done(d, 'e'))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (done(d, 'm') && done(d, 'e')) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  // ---------------- tasbih ----------------
  static Map get tasbih => _a['tasbih'] as Map;
  static int get total => (tasbih['total'] as num).toInt();
  static int todayCount([DateTime? d]) => (((tasbih['days'] as Map)[dayKey(d ?? DateTime.now())]) as num?)?.toInt() ?? 0;
  static int get phrase => (tasbih['phrase'] as num).toInt().clamp(0, tasbihPhrases.length - 1);
  static int get target => (tasbih['target'] as num).toInt();

  static void addTasbih(int n, {bool notify = true}) {
    final t = tasbih;
    t['total'] = total + n;
    final days = t['days'] as Map;
    final k = dayKey(DateTime.now());
    days[k] = ((days[k] as num?)?.toInt() ?? 0) + n;
    AppStore.I.changed(notify: notify);
  }

  static void setTasbih(String k, dynamic v) {
    tasbih[k] = v;
    AppStore.I.changed();
  }
}
