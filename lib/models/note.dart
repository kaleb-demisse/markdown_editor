import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

/// Represents a Markdown note persisted in Cloud Firestore.
class Note {
  static const int defaultColorIndex = -1;

  final String id;
  final String userId;
  final String title;
  final String content;
  final String date;
  final int color;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isPinned;
  final String category;

  const Note({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    required this.date,
    this.color = defaultColorIndex,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
    this.category = '',
  });

  Note copyWith({
    String? id,
    String? userId,
    String? title,
    String? content,
    String? date,
    int? color,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isPinned,
    String? category,
  }) {
    return Note(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      content: content ?? this.content,
      date: date ?? this.date,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isPinned: isPinned ?? this.isPinned,
      category: category ?? this.category,
    );
  }

  /// Parses a note from a FlutterFire map snapshot safely, preserving
  /// backward compatibility with legacy documents lacking timestamps or pins.
  factory Note.fromMap(String id, Map<String, dynamic> data) {
    final String dateStr = (data['date'] as String?) ?? '';
    final DateTime fallbackDate = _parseDateFallback(dateStr);

    return Note(
      id: id,
      userId: (data['userId'] as String?) ?? '',
      title: (data['title'] as String?) ?? 'Untitled',
      content: (data['content'] as String?) ?? '',
      date: dateStr.isNotEmpty ? dateStr : formatDate(fallbackDate),
      color: _parseInt(data['color'], defaultColorIndex),
      createdAt: _parseDateTime(data['createdAt']) ?? fallbackDate,
      updatedAt: _parseDateTime(data['updatedAt']) ?? fallbackDate,
      isPinned: data['isPinned'] == true,
      category: ((data['category'] as String?) ?? '').trim(),
    );
  }

  /// Parses a note from a Firestore REST API document object.
  factory Note.fromFirestoreRest(Map<String, dynamic> doc) {
    final String fullName = (doc['name'] as String?) ?? '';
    final String id = fullName.isEmpty ? '' : fullName.split('/').last;
    final Map<String, dynamic> fields =
        (doc['fields'] as Map<String, dynamic>?) ?? const {};

    final Map<String, dynamic> decoded = {};
    fields.forEach((key, raw) {
      if (raw is Map<String, dynamic>) {
        if (raw.containsKey('stringValue')) {
          decoded[key] = raw['stringValue'];
        } else if (raw.containsKey('integerValue')) {
          decoded[key] = int.tryParse(raw['integerValue'].toString());
        } else if (raw.containsKey('doubleValue')) {
          decoded[key] = (raw['doubleValue'] as num?)?.toInt();
        } else if (raw.containsKey('booleanValue')) {
          decoded[key] = raw['booleanValue'];
        } else if (raw.containsKey('timestampValue')) {
          decoded[key] = raw['timestampValue'];
        }
      }
    });

    final DateTime? serverUpdate = _parseDateTime(doc['updateTime']);
    final DateTime? serverCreate = _parseDateTime(doc['createTime']);
    decoded['createdAt'] ??= serverCreate;
    decoded['updatedAt'] ??= serverUpdate ?? serverCreate;

    return Note.fromMap(id, decoded);
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'userId': userId,
      'title': title,
      'content': content,
      'date': date,
      'color': color,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'isPinned': isPinned,
      'category': category,
    };
  }

  Map<String, dynamic> toFirestoreRestFields() {
    return {
      'userId': {'stringValue': userId},
      'title': {'stringValue': title},
      'content': {'stringValue': content},
      'date': {'stringValue': date},
      'color': {'integerValue': color.toString()},
      'createdAt': {'timestampValue': createdAt.toUtc().toIso8601String()},
      'updatedAt': {'timestampValue': updatedAt.toUtc().toIso8601String()},
      'isPinned': {'booleanValue': isPinned},
      'category': {'stringValue': category},
    };
  }

  int get wordCount => countWords(content);

  int get characterCount => content.length;

  int get readingMinutes {
    final words = wordCount;
    if (words == 0) return 0;
    return (words / 200).ceil();
  }

  String get plainTextExcerpt => buildMarkdownExcerpt(content);

  static int countWords(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  static String formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Strips common Markdown syntax for clean card previews without nested
  /// scrollable widgets inside grid items.
  static String buildMarkdownExcerpt(String markdown, {int maxLength = 220}) {
    if (markdown.trim().isEmpty) return '';
    var text = markdown
        .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
        .replaceAll(RegExp(r'`([^`]*)`'), r'$1')
        .replaceAll(RegExp(r'!\[([^\]]*)\]\([^)]*\)'), r'$1')
        .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]*\)'), r'$1')
        .replaceAll(RegExp(r'^#{1,6}\s+', multiLine: true), '')
        .replaceAll(RegExp(r'^>\s?', multiLine: true), '')
        .replaceAll(RegExp(r'^[-*+]\s+\[[ xX]\]\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^[-*+]\s+', multiLine: true), '')
        .replaceAll(RegExp(r'^\d+\.\s+', multiLine: true), '')
        .replaceAll(RegExp(r'(\*\*|__|~~|\*|_)'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (text.length <= maxLength) return text;
    return '${text.substring(0, maxLength).trimRight()}...';
  }

  static int _parseInt(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }

  static DateTime _parseDateFallback(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed != null) return parsed;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }
}
