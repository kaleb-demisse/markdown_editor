import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

class ImportedMarkdownFile {
  final String title;
  final String content;

  const ImportedMarkdownFile({
    required this.title,
    required this.content,
  });
}

/// Cross-platform Markdown file import/export using byte streams so Android,
/// Linux desktop, macOS, Windows, and Chrome Web work without storage permissions.
class MarkdownFileService {
  const MarkdownFileService();

  Future<ImportedMarkdownFile?> pickAndReadMarkdown() async {
    final PlatformFile? file = await FilePicker.pickFile(
      dialogTitle: 'Import Markdown File',
      type: FileType.custom,
      allowedExtensions: const ['md', 'markdown', 'txt'],
    );
    if (file == null) return null;

    final Uint8List bytes = await file.readAsBytes();
    final String content = utf8.decode(bytes, allowMalformed: true);
    final String title = stripExtension(file.name);

    return ImportedMarkdownFile(
      title: title.isEmpty ? 'Imported Note' : title,
      content: content,
    );
  }

  Future<Uri?> exportMarkdown({
    required String title,
    required String content,
  }) async {
    final String safeName = sanitizeFileName(title);
    final Uint8List bytes = Uint8List.fromList(utf8.encode(content));

    return FilePicker.saveFile(
      dialogTitle: 'Export Markdown Note',
      fileName: '$safeName.md',
      bytes: bytes,
      mimeType: 'text/markdown',
      linuxOptions: const LinuxOptions(
        saveExtensions: ['md', 'markdown', 'txt'],
      ),
      windowsOptions: const WindowsOptions(
        saveExtensions: ['md', 'markdown', 'txt'],
        enforceSaveExtension: false,
      ),
      darwinOptions: const DarwinOptions(
        saveExtensions: ['md', 'markdown', 'txt'],
        enforceSaveExtension: false,
      ),
    );
  }

  static String stripExtension(String fileName) {
    final trimmed = fileName.trim();
    final dotIndex = trimmed.lastIndexOf('.');
    if (dotIndex <= 0) return trimmed;
    return trimmed.substring(0, dotIndex).trim();
  }

  static String sanitizeFileName(String title) {
    final cleaned = title
        .trim()
        .replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_')
        .replaceAll(RegExp(r'\s+'), ' ');
    return cleaned.isEmpty ? 'note' : cleaned;
  }
}
