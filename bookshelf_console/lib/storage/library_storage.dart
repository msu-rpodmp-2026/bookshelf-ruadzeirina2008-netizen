import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/book.dart';

// Собственное исключение (Задание 5)
class LibraryFormatException implements Exception {
  final String message;
  final int line;
  LibraryFormatException(this.message, this.line);

  @override
  String toString() => 'Ошибка в строке $line: $message';
}

class LibraryStorage {
  final String directory;
  const LibraryStorage(this.directory);

  String get _jsonPath => p.join(directory, 'library.json');
  String get _csvPath => p.join(directory, 'library.csv');

  // Загрузка с обработкой исключений (Задание 5)
  Future<List<Book>> load() async {
    final file = File(_jsonPath);
    if (!await file.exists()) {
      print('Файл каталога не найден — создан новый пустой каталог.');
      return [];
    }

    try {
      final content = await file.readAsString();
      final List<dynamic> jsonList = jsonDecode(content);
      return jsonList
          .map((e) => Book.fromJson(e as Map<String, dynamic>))
          .toList();
    } on FormatException catch (e) {
      await file.rename('$_jsonPath.bak');
      print('Файл повреждён: ${e.message}');
      return [];
    } on FileSystemException catch (e) {
      print(
        'Ошибка файловой системы: ${e.message} (код: ${e.osError?.errorCode})',
      );
      rethrow;
    }
  }

  // Сохранение с записью через временный файл (Задание 3)
  Future<void> save(List<Book> books) async {
    await Directory(directory).create(recursive: true);
    final file = File(_jsonPath);
    final tempFile = File('$_jsonPath.tmp');

    final data = books.map((b) => b.toJson()).toList();
    const encoder = JsonEncoder.withIndent('  ');

    await tempFile.writeAsString(encoder.convert(data));
    await tempFile.rename(file.path); // Атомарная замена
  }

  // Экспорт в CSV (Задание 4)
  Future<void> exportCsv(List<Book> books) async {
    await Directory(directory).create(recursive: true);
    final buffer = StringBuffer();
    buffer.writeln('title;author;year;pages;genres;status');
    for (final b in books) {
      final title = b.title.contains(';') ? '"${b.title}"' : b.title;
      final genres = b.genres.join(',');
      buffer.writeln(
        '$title;${b.author};${b.year};${b.pages};$genres;${b.status.name}',
      );
    }
    await File(_csvPath).writeAsString(buffer.toString());
    print('Экспорт в CSV выполнен успешно!');
  }
}
