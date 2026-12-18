import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

/// Sync lifecycle state for locally persisted note records.
enum SyncStatus {
  localOnly,
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete;

  static SyncStatus fromName(String? raw) {
    for (final value in SyncStatus.values) {
      if (value.name == raw) return value;
    }
    return SyncStatus.localOnly;
  }
}

/// Generates 20-character Firestore-compatible random document IDs on-device so
/// offline creations and remote uploads share identical document IDs.
class NoteIdGenerator {
  static const String _alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  static final Random _random = Random.secure();

  static String generate() {
    final buffer = StringBuffer();
    for (var i = 0; i < 20; i++) {
      buffer.write(_alphabet[_random.nextInt(_alphabet.length)]);
    }
    return buffer.toString();
  }
}

/// Represents a Markdown note persisted locally and/or in Cloud Firestore.
class Note {
  static const int defaultColorIndex = -1;
  static const String guestUserId = '__guest__';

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

  /// Parses a note from a FlutterFire or local JSON map snapshot safely,
  /// preserving backward compatibility with legacy documents.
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

  Map<String, dynamic> toLocalJson() => {
        'id': id,
        ...toFirestoreMap(),
      };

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

/// Local database entry pairing a [Note] with offline sync metadata.
class LocalNoteRecord {
  final Note note;
  final SyncStatus syncStatus;
  final DateTime? lastSyncedAt;
  final bool isDeleted;

  const LocalNoteRecord({
    required this.note,
    required this.syncStatus,
    this.lastSyncedAt,
    this.isDeleted = false,
  });

  bool get isPendingSync =>
      syncStatus == SyncStatus.pendingCreate ||
      syncStatus == SyncStatus.pendingUpdate ||
      syncStatus == SyncStatus.pendingDelete;

  LocalNoteRecord copyWith({
    Note? note,
    SyncStatus? syncStatus,
    DateTime? lastSyncedAt,
    bool clearLastSyncedAt = false,
    bool? isDeleted,
  }) {
    return LocalNoteRecord(
      note: note ?? this.note,
      syncStatus: syncStatus ?? this.syncStatus,
      lastSyncedAt:
          clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, Object?> toJson() => {
        'id': note.id,
        'note': note.toLocalJson(),
        'syncStatus': syncStatus.name,
        'lastSyncedAt': lastSyncedAt?.toUtc().toIso8601String(),
        'isDeleted': isDeleted,
      };

  factory LocalNoteRecord.fromJson(String keyId, Map<String, Object?> json) {
    final rawNote = json['note'];
    final noteMap = rawNote is Map
        ? rawNote.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};
    final noteId = (noteMap['id'] as String?) ?? keyId;
    final lastSyncedRaw = json['lastSyncedAt'] as String?;

    return LocalNoteRecord(
      note: Note.fromMap(noteId, noteMap),
      syncStatus: SyncStatus.fromName(json['syncStatus'] as String?),
      lastSyncedAt:
          lastSyncedRaw != null ? DateTime.tryParse(lastSyncedRaw) : null,
      isDeleted: json['isDeleted'] == true,
    );
  }
}
