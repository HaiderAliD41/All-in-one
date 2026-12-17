// Daily ayah / hadith shown on the Today screen (rotates by day of year).
// Translations give the meaning in English; references are listed for checking.

class Reminder {
  final String text;
  final String ref;
  final bool isAyah;
  const Reminder(this.text, this.ref, this.isAyah);
}

const dailyReminders = <Reminder>[
  Reminder('Allah does not burden a soul beyond that it can bear.', 'Quran 2:286', true),
  Reminder('For indeed, with hardship comes ease. Indeed, with hardship comes ease.', 'Quran 94:5-6', true),
  Reminder('Actions are judged by intentions, and everyone will get what they intended.', 'Bukhari 1, Muslim 1907', false),
  Reminder('So remember Me; I will remember you. Be grateful to Me and do not deny Me.', 'Quran 2:152', true),
  Reminder('The most beloved deeds to Allah are those done regularly, even if they are small.', 'Bukhari 6464, Muslim 783', false),
  Reminder('Verily, in the remembrance of Allah do hearts find rest.', 'Quran 13:28', true),
  Reminder('None of you truly believes until he loves for his brother what he loves for himself.', 'Bukhari 13, Muslim 45', false),
  Reminder('And whoever relies upon Allah, then He is sufficient for him.', 'Quran 65:3', true),
  Reminder('The strong person is not the one who overpowers others; the strong person is the one who controls himself when angry.', 'Bukhari 6114, Muslim 2609', false),
  Reminder('O you who believe, seek help through patience and prayer. Indeed, Allah is with the patient.', 'Quran 2:153', true),
  Reminder('Whoever believes in Allah and the Last Day, let him speak good or remain silent.', 'Bukhari 6018, Muslim 47', false),
  Reminder('Say: O My servants who have wronged themselves, do not despair of the mercy of Allah. Indeed, Allah forgives all sins.', 'Quran 39:53', true),
  Reminder('Make things easy and do not make them difficult; give glad tidings and do not drive people away.', 'Bukhari 69, Muslim 1734', false),
  Reminder('And say: My Lord, increase me in knowledge.', 'Quran 20:114', true),
  Reminder('The best of you are those who learn the Quran and teach it.', 'Bukhari 5027', false),
  Reminder('Call upon Me; I will respond to you.', 'Quran 40:60', true),
  Reminder('Whoever takes a path seeking knowledge, Allah makes easy for him a path to Paradise.', 'Muslim 2699', false),
  Reminder('And when My servants ask you about Me, indeed I am near. I respond to the call of the caller when he calls upon Me.', 'Quran 2:186', true),
  Reminder('There are two blessings which many people lose: health and free time.', 'Bukhari 6412', false),
  Reminder('Indeed, prayer prohibits immorality and wrongdoing, and the remembrance of Allah is greater.', 'Quran 29:45', true),
  Reminder('Allah does not look at your appearance or your wealth, but He looks at your hearts and your deeds.', 'Muslim 2564', false),
  Reminder('If you are grateful, I will surely increase you.', 'Quran 14:7', true),
  Reminder('Prayer in congregation is twenty-seven degrees better than prayer offered alone.', 'Bukhari 645, Muslim 650', false),
  Reminder('Perhaps you dislike a thing and it is good for you, and perhaps you love a thing and it is bad for you. Allah knows, while you know not.', 'Quran 2:216', true),
  Reminder('Smiling in the face of your brother is charity.', 'Tirmidhi 1956', false),
  Reminder('By time, indeed mankind is in loss, except those who believe, do righteous deeds, and advise one another to truth and to patience.', 'Quran 103:1-3', true),
  Reminder('The religion is sincerity (naseehah).', 'Muslim 55', false),
  Reminder('So which of the favours of your Lord would you deny?', 'Quran 55:13', true),
  Reminder('When you have decided, then rely upon Allah. Indeed, Allah loves those who rely upon Him.', 'Quran 3:159', true),
  Reminder('O you who believe, remember Allah with much remembrance.', 'Quran 33:41', true),
];

Reminder reminderFor(DateTime d) {
  final doy = d.difference(DateTime(d.year, 1, 1)).inDays;
  return dailyReminders[doy % dailyReminders.length];
}
