/// Converts Gregorian dates to Ethiopian Calendar (Ge'ez) dates
/// and formats East Africa Time (EAT, UTC+03:00).
class EthiopianDate {
  const EthiopianDate({
    required this.year,
    required this.month,
    required this.day,
  });

  final int year;
  final int month;
  final int day;

  static const List<String> monthNamesEn = [
    'Meskerem',
    'Tikimt',
    'Hidar',
    'Tahsas',
    'Tir',
    'Yekatit',
    'Megabit',
    'Miazia',
    'Ginbot',
    'Sene',
    'Hamle',
    'Nehase',
    'Pagume',
  ];

  static const List<String> monthNamesAm = [
    'መስከረም',
    'ጥቅምት',
    'ኅዳር',
    'ታኅሣሥ',
    'ጥር',
    'የካቲት',
    'መጋቢት',
    'ሚያዝያ',
    'ግንቦት',
    'ሰኔ',
    'ሐምሌ',
    'ነሐሴ',
    'ጳጉሜ',
  ];

  static const List<String> monthNamesOm = [
    'Fulbaana',
    'Onkololeessa',
    'Sadaasa',
    'Muddee',
    'Amajjii',
    'Guraandhala',
    'Bitooteessa',
    'Elba',
    'Caamsaa',
    'Waxabajjii',
    'Adooleessa',
    'Hagayya',
    'Qaammee',
  ];

  static const List<String> monthNamesTi = [
    'መስከረም',
    'ጥቅምቲ',
    'ሕዳር',
    'ታሕሳስ',
    'ጥሪ',
    'ለካቲት',
    'መጋቢት',
    'ሚያዝያ',
    'ግንቦት',
    'ሰነ',
    'ሓምለ',
    'ነሓሰ',
    'ጳጉሜን',
  ];

  /// Standard Julian Day Number conversion from Gregorian to Ethiopian Calendar.
  factory EthiopianDate.fromGregorian(DateTime date) {
    final gYear = date.year;
    final gMonth = date.month;
    final gDay = date.day;

    final a = (14 - gMonth) ~/ 12;
    final y = gYear + 4800 - a;
    final m = gMonth + 12 * a - 3;
    final jdn = gDay +
        ((153 * m + 2) ~/ 5) +
        365 * y +
        (y ~/ 4) -
        (y ~/ 100) +
        (y ~/ 400) -
        32045;

    const jdEpochOffset = 1723856;
    final r = (jdn - jdEpochOffset) % 1461;
    final n = (r % 365) + 365 * (r ~/ 1460);

    final ecYear =
        4 * ((jdn - jdEpochOffset) ~/ 1461) + (r ~/ 365) - (r ~/ 1460);
    final ecMonth = (n ~/ 30) + 1;
    final ecDay = (n % 30) + 1;

    return EthiopianDate(year: ecYear, month: ecMonth, day: ecDay);
  }

  String format({bool amharic = false, String? languageCode}) {
    final code = languageCode ?? (amharic ? 'am' : 'en');
    final names = switch (code) {
      'am' => monthNamesAm,
      'om' => monthNamesOm,
      'ti' => monthNamesTi,
      _ => monthNamesEn,
    };
    return '${names[month - 1]} $day, $year';
  }
}

DateTime toEatTime(DateTime utc) => utc.toUtc().add(const Duration(hours: 3));

const Map<String, List<String>> _ethiopianPeriodLabels = {
  'en': ['Night', 'Morning', 'Afternoon', 'Evening'],
  'am': ['ሌሊት', 'ጠዋት', 'ከሰዓት', 'ምሽት'],
  'om': ['Halkan', 'Ganama', 'Waaree', 'Galgala'],
  'ti': ['ለይቲ', 'ቅድሚ ቀትሪ', 'ድሕሪ ቀትሪ', 'ምሸት'],
};

int _ethiopianPeriodIndex(int eatHour) {
  if (eatHour < 6) return 0;
  if (eatHour < 12) return 1;
  if (eatHour < 18) return 2;
  return 3;
}

({int hour, int minute, int period})? _parseEatClock(String raw) {
  final parts = raw.trim().split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
  final etHour24 = (hour - 6 + 24) % 24;
  return (
    hour: etHour24 % 12 == 0 ? 12 : etHour24 % 12,
    minute: minute,
    period: _ethiopianPeriodIndex(hour),
  );
}

/// Returns a UTC [DateTime] as an EAT "HH:mm" string.
String eatClockString(DateTime utc) {
  final eat = toEatTime(utc);
  return '${eat.hour.toString().padLeft(2, '0')}:${eat.minute.toString().padLeft(2, '0')}';
}

/// Formats an EAT "HH:mm" clock time in the Ethiopian 12-hour clock,
/// where the day starts at 06:00 EAT. Example: 09:00 -> "3:00 Morning".
String formatEthiopianTime(String raw, {String languageCode = 'en'}) {
  final parsed = _parseEatClock(raw);
  if (parsed == null) return raw;
  final labels = _ethiopianPeriodLabels[languageCode] ?? _ethiopianPeriodLabels['en']!;
  final minute = parsed.minute.toString().padLeft(2, '0');
  return '${parsed.hour}:$minute ${labels[parsed.period]}';
}

/// Formats a UTC [DateTime] in the Ethiopian 12-hour clock.
String formatEthiopianTimeUtc(DateTime utc, {String languageCode = 'en'}) =>
    formatEthiopianTime(eatClockString(utc), languageCode: languageCode);

/// Formats an EAT "HH:mm" slot range in the Ethiopian 12-hour clock.
String formatEthiopianTimeRange(
  String startRaw,
  String endRaw, {
  String languageCode = 'en',
}) {
  final start = _parseEatClock(startRaw);
  final end = _parseEatClock(endRaw);
  if (start == null || end == null) return '$startRaw - $endRaw';
  final startText =
      '${start.hour}:${start.minute.toString().padLeft(2, '0')}';
  final endText = '${end.hour}:${end.minute.toString().padLeft(2, '0')}';
  if (start.period == end.period) {
    final labels = _ethiopianPeriodLabels[languageCode] ?? _ethiopianPeriodLabels['en']!;
    return '$startText - $endText ${labels[start.period]}';
  }
  return '${formatEthiopianTime(startRaw, languageCode: languageCode)} - '
      '${formatEthiopianTime(endRaw, languageCode: languageCode)}';
}
