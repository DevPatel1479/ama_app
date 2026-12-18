import 'package:cloud_firestore/cloud_firestore.dart';

/// Defensive, type-safe JSON & Firestore parsing helpers used across models
/// so malformed or unexpectedly typed API/Firestore payloads never crash the UI.
class ModelParsers {
  ModelParsers._();

  static String asString(dynamic value, [String fallback = '']) {
    if (value == null) return fallback;
    return value.toString();
  }

  static String? asNullableString(dynamic value) {
    if (value == null) return null;
    return value.toString();
  }

  static int asInt(dynamic value, [int fallback = 0]) {
    return asNullableInt(value) ?? fallback;
  }

  static int? asNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.isFinite ? value.toInt() : null;
    if (value is Timestamp) return value.millisecondsSinceEpoch;
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      final asInt = int.tryParse(trimmed);
      if (asInt != null) return asInt;
      final asDouble = double.tryParse(trimmed);
      return (asDouble != null && asDouble.isFinite) ? asDouble.toInt() : null;
    }
    return null;
  }

  static bool asBool(dynamic value, [bool fallback = false]) {
    return asNullableBool(value) ?? fallback;
  }

  static bool? asNullableBool(dynamic value) {
    if (value == null) return null;
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final v = value.trim().toLowerCase();
      if (v == 'true' || v == '1' || v == 'yes') return true;
      if (v == 'false' || v == '0' || v == 'no') return false;
    }
    return null;
  }

  static Map<String, dynamic>? asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return Map<String, dynamic>.from(
        value.map((k, v) => MapEntry(k.toString(), v)),
      );
    }
    return null;
  }

  static List<Map<String, dynamic>> asMapList(dynamic value) {
    if (value is! List) return const [];
    final result = <Map<String, dynamic>>[];
    for (final item in value) {
      final map = asMap(item);
      if (map != null) result.add(map);
    }
    return result;
  }

  static List<String> asStringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .where((item) => item != null)
        .map((item) => item.toString())
        .toList();
  }

  /// Normalizes a Firestore Timestamp, `{_seconds, _nanoseconds}` map, numeric
  /// seconds/milliseconds, or ISO string into epoch milliseconds.
  static int asEpochMillis(dynamic value, [int fallback = 0]) {
    if (value == null) return fallback;
    if (value is Timestamp) return value.millisecondsSinceEpoch;
    if (value is DateTime) return value.millisecondsSinceEpoch;
    if (value is Map) {
      final seconds = asNullableInt(value['_seconds'] ?? value['seconds']);
      if (seconds != null) {
        final nanos =
            asNullableInt(value['_nanoseconds'] ?? value['nanoseconds']) ?? 0;
        return seconds * 1000 + (nanos ~/ 1000000);
      }
      return fallback;
    }
    if (value is num) {
      if (!value.isFinite) return fallback;
      final n = value.toInt();
      if (n <= 0) return fallback;
      return n < 1000000000000 ? n * 1000 : n;
    }
    if (value is String) {
      final cleaned = value.trim();
      if (cleaned.isEmpty) return fallback;
      final parsedDouble = double.tryParse(cleaned);
      final parsedNum =
          int.tryParse(cleaned) ??
          ((parsedDouble != null && parsedDouble.isFinite)
              ? parsedDouble.toInt()
              : null);
      if (parsedNum != null) {
        return parsedNum < 1000000000000 ? parsedNum * 1000 : parsedNum;
      }
      final dt = DateTime.tryParse(cleaned);
      if (dt != null) return dt.millisecondsSinceEpoch;
    }
    return fallback;
  }

  /// Safely converts epoch seconds/ms/Firestore Timestamp/Map/ISO string into a
  /// local [DateTime], returning `null` if invalid or out of DateTime bounds.
  static DateTime? asDateTime(dynamic value) {
    if (value == null) return null;
    try {
      if (value is DateTime) return value.toLocal();
      if (value is Timestamp) return value.toDate().toLocal();
      if (value is Map) {
        final seconds = asNullableInt(value['_seconds'] ?? value['seconds']);
        if (seconds != null) {
          final nanos =
              asNullableInt(value['_nanoseconds'] ?? value['nanoseconds']) ?? 0;
          return DateTime.fromMillisecondsSinceEpoch(
            seconds * 1000 + (nanos ~/ 1000000),
            isUtc: true,
          ).toLocal();
        }
        return null;
      }
      if (value is num) {
        final n = value.toInt();
        if (n <= 0) return null;
        final millis = n < 1000000000000 ? n * 1000 : n;
        return DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
      }
      if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isEmpty) return null;
        final iso = DateTime.tryParse(trimmed);
        if (iso != null) return iso.toLocal();
        final parsedNum = int.tryParse(trimmed);
        if (parsedNum != null) {
          final millis = parsedNum < 1000000000000
              ? parsedNum * 1000
              : parsedNum;
          return DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
