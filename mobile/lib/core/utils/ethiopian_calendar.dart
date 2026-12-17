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
