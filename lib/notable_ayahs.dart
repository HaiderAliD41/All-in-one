// Important ayahs: shown in colour in the reader with a fact button,
// listed in Quran → Highlights, and used as the daily ayah on Today.
// Facts come from well-known hadith and tafsir reports; sources are named so they can be checked.
import 'package:flutter/material.dart';

class NotableCat {
  final String id, name;
  final Color color;
  final IconData icon;
  const NotableCat(this.id, this.name, this.color, this.icon);
}

const notableCats = {
  'virtue': NotableCat('virtue', 'Virtue & protection', Color(0xFFE0A526), Icons.shield_moon_outlined),
  'history': NotableCat('history', 'Revelation history', Color(0xFF8E6BE8), Icons.history_edu),
  'dua': NotableCat('dua', 'Dua', Color(0xFF1FB89A), Icons.front_hand_outlined),
  'law': NotableCat('law', 'Turning-point ruling', Color(0xFF3D8BFD), Icons.gavel_rounded),
  'wonder': NotableCat('wonder', 'Remarkable', Color(0xFFF0607A), Icons.auto_awesome),
};

class Notable {
  final String from; // first ayah key, e.g. "2:255"
  final int count; // number of ayahs in the passage
  final String title, cat, fact, revealed;
  final bool daily; // short enough for the daily ayah card
  const Notable(this.from, this.title, this.cat, this.fact, this.revealed, {this.count = 1, this.daily = true});
  int get surah => int.parse(from.split(':')[0]);
  int get ayah => int.parse(from.split(':')[1]);
  String get ref => count == 1 ? from : '$from-${ayah + count - 1}';
  NotableCat get category => notableCats[cat]!;
}

const notables = <Notable>[
  Notable('1:1', 'Al-Fatihah, the Opening', 'virtue',
      'Called Umm al-Kitab (Mother of the Book) and "the seven oft-repeated verses" (15:87). There is no prayer without it (Bukhari 756). The Prophet ﷺ called it the greatest surah in the Quran (Bukhari 4474).',
      'Makki. Among the earliest revelations and the first complete surah revealed, according to many scholars.',
      count: 7, daily: false),
  Notable('96:1', 'The first words revealed: "Read"', 'history',
      'The very first revelation. Jibreel came to the Prophet ﷺ in the Cave of Hira and said "Read!" three times, then recited these five ayahs (Bukhari 3).',
      'Makki. Cave of Hira on Jabal an-Nur, in Ramadan, around 610 CE, when the Prophet ﷺ was 40.',
      count: 5),
  Notable('74:1', 'O you wrapped in cloak', 'history',
      'Revealed after a pause in revelation. The Prophet ﷺ saw Jibreel between the sky and the earth, went home shaking and said "Cover me". Then these ayahs came, telling him to rise and warn (Bukhari 4925).',
      'Makki. The start of the open call, shortly after the first revelation.',
      count: 5),
  Notable('2:255', 'Ayat al-Kursi', 'virtue',
      'The greatest ayah in the Quran (Muslim 810). Whoever recites it at bedtime has a guardian from Allah until morning (Bukhari 2311). Reciting it after every fard prayer is reported to lead to Jannah (Nasa\'i, al-Kubra 9848).',
      'Madani, in Surah Al-Baqarah, the first long surah revealed in Madinah.',
      daily: false),
  Notable('2:285', 'The last two ayahs of Al-Baqarah', 'virtue',
      'Whoever recites these two ayahs at night, they will suffice him (Bukhari 5009). They were among the three things given to the Prophet ﷺ on the night of the Mi\'raj (Muslim 173).',
      'Madani. Their gift is linked in hadith to the Night Journey.',
      count: 2, daily: false),
  Notable('2:286', 'Allah does not burden a soul beyond its capacity', 'dua',
      'Ends with the dua "Our Lord, do not take us to task if we forget or err". After it was recited, Allah said "I have done so" to each part (Muslim 126).',
      'Madani. Revealed when the companions were worried by the previous ayah about being accounted for their thoughts (Muslim 125).'),
  Notable('2:281', 'Fear a Day when you will be returned to Allah', 'history',
      'According to Ibn Abbas, this was the last ayah of the Quran to be revealed (Nasa\'i, al-Kubra 11057).',
      'Madani. Reported to have come a few days before the Prophet ﷺ passed away in 11 AH.'),
  Notable('5:3', 'Today I have perfected your religion', 'history',
      'A Jewish man told Umar that if this ayah had come to them they would have made that day a festival. Umar said he knew exactly when and where it came down (Bukhari 45).',
      'Madani. The Day of Arafah, a Friday, during the Farewell Hajj in 10 AH, about three months before the Prophet ﷺ passed away.'),
  Notable('2:144', 'Turn your face toward al-Masjid al-Haram', 'law',
      'The change of qiblah from Jerusalem to the Kaaba. Muslims had prayed toward Bayt al-Maqdis for 16 or 17 months after the Hijrah (Bukhari 40). A group heard the news mid-prayer and turned around while praying.',
      'Madani. Around Rajab or Sha\'ban, 2 AH. The masjid where this happened is known as Masjid al-Qiblatayn.'),
  Notable('2:183', 'Fasting is prescribed for you', 'law',
      'The command to fast in Ramadan, as it was prescribed for nations before.',
      'Madani. 2 AH, the same year as the Battle of Badr, which was fought in Ramadan.'),
  Notable('2:185', 'The month of Ramadan in which the Quran was sent down', 'wonder',
      'The Quran was sent down to the lowest heaven in one go on Laylat al-Qadr, then revealed to the Prophet ﷺ over about 23 years (reported from Ibn Abbas).',
      'Madani. 2 AH, with the rulings of fasting.'),
  Notable('97:1', 'Laylat al-Qadr', 'virtue',
      'The Night of Decree is better than a thousand months. Whoever stands in prayer in it with faith and hope of reward is forgiven his past sins (Bukhari 1901). Seek it in the odd nights of the last ten of Ramadan (Bukhari 2017).',
      'Makki according to most scholars.',
      count: 5),
  Notable('17:1', 'The Night Journey', 'history',
      'Al-Isra: the Prophet ﷺ was taken by night from al-Masjid al-Haram to al-Masjid al-Aqsa, then raised through the heavens (Mi\'raj), where the five daily prayers were made obligatory.',
      'Makki. Late in the Makkan period, commonly dated about a year before the Hijrah.'),
  Notable('9:40', '"Do not grieve; Allah is with us"', 'history',
      'Said by the Prophet ﷺ to Abu Bakr in the Cave of Thawr when the Quraysh trackers stood at its mouth. Abu Bakr said "If one of them looked at his feet he would see us" (Bukhari 3653).',
      'Madani (Surah At-Tawbah, 9 AH), recalling the Hijrah of 622 CE.'),
  Notable('8:17', 'You did not throw when you threw', 'history',
      'At Badr the Prophet ﷺ threw a handful of dust toward the army of Quraysh. Allah says it was He who made it reach them.',
      'Madani. After the Battle of Badr, Ramadan 2 AH.'),
  Notable('3:139', 'Do not weaken and do not grieve', 'history',
      'Consolation to the believers after the losses at Uhud, where about seventy companions were martyred, including Hamzah.',
      'Madani. After the Battle of Uhud, Shawwal 3 AH.'),
  Notable('48:1', 'We have given you a clear victory', 'history',
      'Revealed about the Treaty of Hudaybiyyah, which looked like a setback. The Prophet ﷺ said: "A surah has come to me tonight that is dearer to me than everything the sun rises upon" (Bukhari 4177).',
      'Madani. On the way back from Hudaybiyyah, Dhul Qa\'dah 6 AH.'),
  Notable('110:1', 'When the victory of Allah comes', 'history',
      'Ibn Abbas explained it to Umar as a sign that the Prophet\'s ﷺ time was near (Bukhari 4970). It is among the last complete surahs revealed.',
      'Madani. Reported around the Farewell Hajj, 10 AH.',
      count: 3),
  Notable('24:11', 'The slander against Aishah', 'history',
      'Part of ten ayahs that declared the innocence of Aishah after the slander (al-Ifk), after a month of waiting for revelation (Bukhari 4750).',
      'Madani. After the campaign of Banu al-Mustaliq, around 5 or 6 AH.'),
  Notable('58:1', 'Allah has heard the woman who disputed with you', 'history',
      'Khawlah bint Tha\'labah complained about her husband\'s zihar. Aishah said: "Glory be to the One whose hearing encompasses all voices. She was speaking in a corner of the room and I could not hear some of it" (Ibn Majah 188).',
      'Madani.'),
  Notable('80:1', 'He frowned and turned away', 'history',
      'About the blind companion Abdullah ibn Umm Maktum, who came asking to learn while the Prophet ﷺ was busy with Qurayshi leaders (Tirmidhi 3331). The Prophet ﷺ honoured him afterwards.',
      'Makki.'),
  Notable('111:1', 'Perish the hands of Abu Lahab', 'history',
      'When the Prophet ﷺ called the clans of Quraysh from Mount Safa, his uncle Abu Lahab said "Perish you! Is this why you gathered us?" and this surah came down (Bukhari 4971).',
      'Makki. Early, around the start of the open call.'),
  Notable('30:2', 'The Romans have been defeated', 'wonder',
      'Foretold that the Byzantines, then crushed by Persia, would win within a few years (bid\' = 3 to 9). It came true, and the companions rejoiced (Tirmidhi 3193).',
      'Makki. Around 615 to 616 CE, after Persia took Jerusalem.',
      count: 3),
  Notable('54:1', 'The moon was split', 'wonder',
      'The people of Makkah asked for a sign and the moon split into two parts, with Mount Hira between them (Bukhari 3868).',
      'Makki.'),
  Notable('105:1', 'The People of the Elephant', 'wonder',
      'Abrahah\'s army came with an elephant to destroy the Kaaba and was destroyed by flocks of birds. This was the Year of the Elephant, the year the Prophet ﷺ was born.',
      'Makki. Recalls events of about 570 CE.',
      count: 5),
  Notable('2:282', 'The longest ayah in the Quran', 'wonder',
      'The ayah of debt: write down loans and contracts with witnesses. It is the longest single ayah in the Quran.',
      'Madani.', daily: false),
  Notable('108:1', 'Al-Kawthar', 'wonder',
      'The shortest surah, three ayahs. Al-Kawthar is a river in Jannah promised to the Prophet ﷺ (Muslim 400).',
      'Makki according to most. Revealed as comfort when an enemy mocked the Prophet ﷺ as cut off after his sons died.',
      count: 3),
  Notable('55:13', 'Which of the favours of your Lord will you deny?', 'wonder',
      'Repeated 31 times in Surah Ar-Rahman. When the Prophet ﷺ recited this surah to the jinn, they replied each time: "None of Your favours do we deny, our Lord" (Tirmidhi 3291).',
      'Makki according to most.'),
  Notable('112:1', 'Say: He is Allah, the One', 'virtue',
      'Equal to a third of the Quran (Bukhari 5013). A companion who loved reciting it was told his love of it would enter him into Jannah (Bukhari 774).',
      'Reported as an answer when the polytheists asked the Prophet ﷺ to describe his Lord (Tirmidhi 3364).',
      count: 4),
  Notable('113:1', 'Al-Falaq and An-Nas', 'virtue',
      'The two surahs of seeking refuge. The Prophet ﷺ recited them, blew into his hands and wiped over his body every night (Bukhari 5017). Recite them morning and evening.',
      'Most scholars say Madani.',
      count: 5),
  Notable('18:1', 'The opening of Surah Al-Kahf', 'virtue',
      'Whoever memorises the first ten ayahs of Al-Kahf is protected from the Dajjal (Muslim 809). Reading Al-Kahf on Friday gives light between the two Fridays (Hakim).',
      'Makki. Reported as an answer to Quraysh, who on the advice of Jewish rabbis asked about the youths of the cave, Dhul-Qarnayn and the soul.',
      count: 10, daily: false),
  Notable('17:85', 'They ask you about the soul', 'history',
      'Some Jews asked the Prophet ﷺ about the ruh; he waited, then this ayah came: "Say, the soul is of the affair of my Lord, and you have been given only a little knowledge" (Bukhari 125).',
      'Reported in Madinah in Bukhari\'s narration, though the surah is Makki.'),
  Notable('67:1', 'Surah Al-Mulk', 'virtue',
      'A surah of thirty ayahs that intercedes for its reader until he is forgiven (Tirmidhi 2891). The Prophet ﷺ would not sleep until he recited it with As-Sajdah (Tirmidhi 2892).',
      'Makki.', count: 30, daily: false),
  Notable('24:35', 'Ayat an-Nur: Allah is the Light of the heavens and the earth', 'wonder',
      'The famous parable of light: a niche, a lamp in glass like a shining star, lit from a blessed olive tree, "light upon light".',
      'Madani.', daily: false),
  Notable('3:190', 'In the creation of the heavens and the earth are signs', 'virtue',
      'The Prophet ﷺ would recite these ayahs when he woke at night for Tahajjud, looking at the sky (Bukhari 4569). It is reported that he wept the night they came down (Ibn Hibban 620).',
      'Madani.', count: 2),
  Notable('33:56', 'Allah and His angels send blessings on the Prophet', 'virtue',
      'The command to send salawat. Whoever sends one salawat upon the Prophet ﷺ, Allah sends ten upon him (Muslim 408).',
      'Madani.'),
  Notable('5:90', 'Wine and gambling are filth', 'law',
      'The final step in forbidding alcohol, after 2:219 and 4:43. When it was announced, people poured out their wine until it flowed in the streets of Madinah (Bukhari 2464).',
      'Madani. Reported after Uhud, around 3 or 4 AH.', count: 2),
  Notable('2:256', 'No compulsion in religion', 'law',
      'Some Ansar had children raised Jewish before Islam; when Banu an-Nadir left Madinah they wanted to keep them back, and this ayah came (Abu Dawud 2682).',
      'Madani.'),
  Notable('9:118', 'The three who were left behind', 'history',
      'Ka\'b ibn Malik and two others stayed back from Tabuk without excuse and admitted it. After fifty days of boycott their repentance was accepted with this ayah (Bukhari 4418).',
      'Madani. After the expedition of Tabuk, 9 AH.'),
  Notable('9:128', 'There has come to you a Messenger from among yourselves', 'wonder',
      'When the Quran was compiled, Zayd ibn Thabit found the end of At-Tawbah written only with Khuzaymah al-Ansari (Bukhari 4986).',
      'Madani.', count: 2),
  Notable('33:40', 'Muhammad is the Seal of the Prophets', 'law',
      'Muhammad ﷺ is not the father of any of your men but the Messenger of Allah and the last of the prophets.',
      'Madani. Revealed about Zayd ibn Harithah, who had been called "Zayd ibn Muhammad" before adoption by name was ended.'),
  Notable('3:97', 'Hajj is a duty owed to Allah', 'law',
      'Hajj to the House is obligatory on everyone who is able to find a way.',
      'Madani. Hajj was made obligatory around 9 AH according to many scholars.'),
  Notable('94:5', 'With hardship comes ease', 'virtue',
      'Said twice. Ibn Masud and others explained that one hardship cannot overcome two eases: "hardship" has the definite article both times (the same hardship), while "ease" is indefinite (two different eases).',
      'Makki. Comfort to the Prophet ﷺ during the hard years in Makkah.', count: 2),
  Notable('21:87', 'The dua of Yunus', 'dua',
      '"There is no god but You, glory be to You, I was among the wrongdoers." No Muslim calls with it for anything except that Allah answers him (Tirmidhi 3505).',
      'Makki. Said by Yunus in the darkness of the whale.'),
  Notable('2:201', 'Our Lord, give us good in this world', 'dua',
      'The dua the Prophet ﷺ made most often (Bukhari 6389).',
      'Madani. Revealed among the rites of Hajj.'),
  Notable('103:1', 'By time', 'virtue',
      'Imam ash-Shafi\'i said if people reflected on this surah alone it would be enough for them. Companions reportedly would not part without reciting it to each other (Tabarani).',
      'Makki.', count: 3),
  Notable('39:53', 'Do not despair of the mercy of Allah', 'virtue',
      'Often called the most hopeful ayah in the Quran. Reported to have come about people of shirk who had killed and sinned and asked if there was any hope for them (Bukhari 4810).',
      'Makki.'),
  Notable('31:34', 'The five keys of the unseen', 'wonder',
      'The Hour, the rain, what is in the wombs, what one will earn tomorrow and where one will die. The Prophet ﷺ called these the keys of the unseen that only Allah knows (Bukhari 4778).',
      'Makki.'),
  Notable('50:16', 'We are closer to him than his jugular vein', 'wonder',
      'Allah knows what a person\'s soul whispers to him.',
      'Makki.'),
  Notable('2:186', 'I am near', 'dua',
      'When My servants ask you about Me, I am near. I answer the call of the caller when he calls on Me.',
      'Madani. Placed within the ayahs of fasting.'),
  Notable('65:2', 'Whoever fears Allah, He makes a way out for him', 'virtue',
      'And provides for him from where he does not expect. Reported revealed about Awf ibn Malik, whose son was captured, and who was told to keep saying "La hawla wa la quwwata illa billah".',
      'Madani.', count: 2),
  Notable('13:28', 'In the remembrance of Allah hearts find rest', 'virtue',
      'Those who believe and whose hearts are at peace in the remembrance of Allah.',
      'Madani according to many, though the surah has Makki style.'),
  Notable('20:14', 'Establish prayer for My remembrance', 'history',
      'Allah spoke to Musa at the valley of Tuwa. Surah Ta-Ha is linked to the conversion of Umar ibn al-Khattab, who read its opening at his sister\'s house (Ibn Ishaq).',
      'Makki. Already revealed before Umar accepted Islam, in the sixth year of prophethood.'),
  Notable('49:13', 'We made you nations and tribes', 'law',
      'So that you may know one another. The most noble of you with Allah is the most God-fearing.',
      'Madani. Reported revealed around the conquest of Makkah, when Bilal gave the adhan on top of the Kaaba.'),
];

/// Every ayah key covered by a notable passage → the passage.
final Map<String, Notable> notableByKey = () {
  final m = <String, Notable>{};
  for (final n in notables) {
    for (var i = 0; i < n.count; i++) {
      m['${n.surah}:${n.ayah + i}'] = n;
    }
  }
  return m;
}();

final _daily = notables.where((n) => n.daily).toList();

/// Ayah of the day (same for the whole day, cycles through the list).
Notable dailyNotable(DateTime d) {
  final day = DateTime(d.year, d.month, d.day).difference(DateTime(2024, 1, 1)).inDays;
  return _daily[day % _daily.length];
}
