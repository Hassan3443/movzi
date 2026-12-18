import 'package:intl/intl.dart';

/// Cairo time and date formatting.
///
/// Timestamps arrive as UTC ISO-8601 strings. Egypt observes daylight saving
/// again since 2023 (UTC+3 from late April to late October, UTC+2 otherwise),
/// and Dart has no timezone database, so the offset is computed from the
/// published Egyptian rule rather than hard-coded. This is the one place to
/// swap for a tz-database package if the rule changes.
abstract final class CairoDate {
  static const int _standardOffsetHours = 2;
  static const int _dstOffsetHours = 3;

  static const List<String> _arabicWeekdays = <String>[
    'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
  ];
  static const List<String> _englishWeekdays = <String>[
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
  ];
  static const List<String> _arabicMonths = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];
  static const List<String> _englishMonths = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// A UTC instant as Cairo wall-clock time. The returned DateTime keeps its
  /// `isUtc` flag so arithmetic stays honest, but its calendar fields are
  /// Cairo's, which is what every formatter below reads.
  static DateTime toCairo(DateTime instant) {
    final DateTime utc = instant.toUtc();
    return utc.add(Duration(hours: offsetHoursAt(utc)));
  }

  /// UTC+3 while Egyptian summer time is in force, UTC+2 otherwise.
  static int offsetHoursAt(DateTime utcInstant) {
    final DateTime utc = utcInstant.toUtc();
    final DateTime start = _lastWeekdayOfMonth(utc.year, 4, DateTime.friday)
        .subtract(const Duration(hours: _standardOffsetHours));
    final DateTime end = _lastWeekdayOfMonth(utc.year, 10, DateTime.friday)
        .subtract(const Duration(hours: _dstOffsetHours));
    final bool inSummer = !utc.isBefore(start) && utc.isBefore(end);
    return inSummer ? _dstOffsetHours : _standardOffsetHours;
  }

  /// Midnight of the last given weekday in a month, in local standard terms.
  static DateTime _lastWeekdayOfMonth(int year, int month, int weekday) {
    final DateTime lastDay = DateTime.utc(year, month + 1, 0);
    final int delta = (lastDay.weekday - weekday) % 7;
    return DateTime.utc(year, month, lastDay.day - delta);
  }

  static String time(DateTime instant, {required bool arabic}) {
    final DateTime local = toCairo(instant);
    final int hour24 = local.hour;
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String minute = local.minute.toString().padLeft(2, '0');
    final String suffix = hour24 < 12
        ? (arabic ? 'ص' : 'AM')
        : (arabic ? 'م' : 'PM');
    return '$hour12:$minute $suffix';
  }

  /// `الأحد 14 ديسمبر` / `Sun 14 Dec`.
  static String dayMonth(DateTime instant, {required bool arabic}) {
    final DateTime local = toCairo(instant);
    final String weekday = arabic
        ? _arabicWeekdays[local.weekday - 1]
        : _englishWeekdays[local.weekday - 1];
    final String month = arabic
        ? _arabicMonths[local.month - 1]
        : _englishMonths[local.month - 1];
    return '$weekday ${local.day} $month';
  }

  /// `الأحد 14 ديسمبر، 3:40 م` / `Sun 14 Dec, 3:40 PM`.
  static String dateTime(DateTime instant, {required bool arabic}) {
    final String joiner = arabic ? '، ' : ', ';
    return '${dayMonth(instant, arabic: arabic)}$joiner${time(instant, arabic: arabic)}';
  }

  /// A month and its year, for a period filter: `ديسمبر 2026` / `Dec 2026`.
  static String monthYear(DateTime instant, {required bool arabic}) {
    final DateTime local = toCairo(instant);
    final String month = arabic
        ? _arabicMonths[local.month - 1]
        : _englishMonths[local.month - 1];
    return '$month ${local.year}';
  }

  /// Full date for receipts and invoices: `14 ديسمبر 2026`.
  static String fullDate(DateTime instant, {required bool arabic}) {
    final DateTime local = toCairo(instant);
    final String month = arabic
        ? _arabicMonths[local.month - 1]
        : _englishMonths[local.month - 1];
    return '${local.day} $month ${local.year}';
  }

  /// `اليوم 3:40 م`, `غدًا 9:00 ص`, `الأحد 14 ديسمبر، 3:40 م`.
  ///
  /// `weekday: false` drops the day name from the longer form and keeps the date:
  /// `14 ديسمبر، 3:40 م`. A narrow row runs out of room before the date does, and
  /// the date is the fact while the weekday is the courtesy.
  static String dayOrDate(DateTime instant,
      {required bool arabic, DateTime? now, bool weekday = true}) {
    final DateTime reference = now ?? DateTime.now();
    final DateTime local = toCairo(instant);
    final DateTime today = toCairo(reference);
    final int dayDelta = _dateOnly(local).difference(_dateOnly(today)).inDays;
    final String clock = time(instant, arabic: arabic);
    if (dayDelta == 0) {
      return arabic ? 'اليوم $clock' : 'Today $clock';
    }
    if (dayDelta == 1) {
      return arabic ? 'غدًا $clock' : 'Tomorrow $clock';
    }
    if (dayDelta == -1) {
      return arabic ? 'أمس $clock' : 'Yesterday $clock';
    }
    if (!weekday) {
      final String month = arabic
          ? _arabicMonths[local.month - 1]
          : _englishMonths[local.month - 1];
      final String joiner = arabic ? '، ' : ', ';
      return '${local.day} $month$joiner$clock';
    }
    return dateTime(instant, arabic: arabic);
  }

  /// `قبل 5 دقائق` / `5 min ago`, `الآن` / `now`.
  static String relative(DateTime instant, {required bool arabic, DateTime? now}) {
    final DateTime reference = now ?? DateTime.now();
    final Duration diff = reference.toUtc().difference(instant.toUtc());
    if (diff.inSeconds.abs() < 45) {
      return arabic ? 'الآن' : 'now';
    }
    if (diff.inMinutes.abs() < 60) {
      final int minutes = diff.inMinutes.abs();
      if (arabic) {
        return diff.isNegative ? 'خلال $minutes دقيقة' : 'قبل $minutes دقيقة';
      }
      return diff.isNegative ? 'in $minutes min' : '$minutes min ago';
    }
    if (diff.inHours.abs() < 24) {
      final int hours = diff.inHours.abs();
      if (arabic) {
        return diff.isNegative ? 'خلال $hours ساعة' : 'قبل $hours ساعة';
      }
      return diff.isNegative ? 'in $hours h' : '$hours h ago';
    }
    final int days = diff.inDays.abs();
    if (arabic) {
      return diff.isNegative ? 'خلال $days يوم' : 'قبل $days يوم';
    }
    return diff.isNegative ? 'in $days d' : '$days d ago';
  }

  /// Countdown for a quote that expires: `8:12` (mm:ss) or `انتهت`.
  static String countdown(DateTime expiresAt, {required bool arabic, DateTime? now}) {
    final Duration left = expiresAt.toUtc().difference((now ?? DateTime.now()).toUtc());
    if (left.isNegative || left.inSeconds == 0) {
      return arabic ? 'انتهت' : 'expired';
    }
    final String minutes = left.inMinutes.toString().padLeft(2, '0');
    final String seconds = (left.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  static DateTime _dateOnly(DateTime value) {
    return DateTime.utc(value.year, value.month, value.day);
  }

  /// A Cairo wall-clock date and hour as the UTC instant the API wants. The
  /// offset depends on the instant (Egypt runs summer time), so it is resolved at
  /// the candidate instant rather than assumed from today.
  static DateTime wallToInstant(int year, int month, int day, int hour) {
    final DateTime naive = DateTime.utc(year, month, day, hour);
    final DateTime firstGuess = naive.subtract(Duration(hours: offsetHoursAt(naive)));
    return naive.subtract(Duration(hours: offsetHoursAt(firstGuess)));
  }

  /// ISO-8601 UTC with milliseconds, the shape the API expects.
  static String toWire(DateTime value) {
    return DateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'").format(value.toUtc());
  }

  /// Parses an API timestamp. Tolerates a missing zone designator by assuming
  /// UTC, which is what the contract promises.
  static DateTime? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return null;
    }
    return parsed.isUtc ? parsed : DateTime.utc(
      parsed.year,
      parsed.month,
      parsed.day,
      parsed.hour,
      parsed.minute,
      parsed.second,
    );
  }
}
