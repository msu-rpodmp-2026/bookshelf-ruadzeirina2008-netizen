import 'dart:io';
import 'dart:convert';
import 'dart:async';

import 'package:bookshelf_console/models/library.dart';
import 'package:bookshelf_console/models/book.dart';
import 'package:bookshelf_console/models/reading_status.dart';
import 'package:bookshelf_console/storage/library_storage.dart';
import 'package:bookshelf_console/services/open_library_service.dart';

// --- ЗАДАНИЕ 2: Имитация длительной операции ---
Future<String> slowTask(String name, int seconds) async {
  await Future.delayed(Duration(seconds: seconds));
  return 'Задача $name завершена';
}

void main() async {
  final storage = LibraryStorage('data');
  final library = Library<Book>();
  final openLibraryService = OpenLibraryService();

  // 1. ЗАГРУЗКА ДАННЫХ ПРИ СТАРТЕ
  print('Загрузка данных из файла...');
  final loadedBooks = await storage.load();
  for (var b in loadedBooks) {
    library.add(b);
  }

  if (!await File('data/library.json').exists()) {
    library.add(
      Book(
        title: 'Основы Dart',
        author: 'С. А. Чернышев',
        year: 2024,
        pages: 521,
        genres: {'учебник'},
        status: ReadingStatus.reading,
      ),
    );
    library.add(
      PaperBook(
        title: 'Мастер и Маргарита',
        author: 'М. А. Булгаков',
        year: 1967,
        pages: 480,
        genres: {'роман'},
        status: ReadingStatus.finished,
        shelf: 'A1',
      ),
    );
    library.add(
      EBook(
        title: 'Дюна',
        author: 'Ф. Герберт',
        year: 1965,
        pages: 800,
        genres: {'фантастика'},
        format: 'PDF',
        sizeMb: 2.5,
      ),
    );
    library.add(
      AudioBook(
        title: '1984',
        author: 'Дж. Оруэлл',
        year: 1949,
        pages: 320,
        genres: {'фантастика'},
        duration: Duration(hours: 10, minutes: 30),
        narrator: 'Иван Иванов',
      ),
    );
    await storage.save(library.items);
  }

  var running = true;
  while (running) {
    printMenu();
    stdout.write('> ');
    final input = stdin.readLineSync(encoding: utf8);
    if (input == null) {
      print('\nВвод завершен. Работа программы остановлена.');
      break;
    }
    final command = input.trim();

    switch (command) {
      case '1':
        for (final item in library.items) {
          item.printCard();
        }
        break;
      case '2':
        stdout.write('Поиск: ');
        final inputQuery = stdin.readLineSync(encoding: utf8);
        if (inputQuery == null) break;
        final query = inputQuery.trim();
        final results = library.search(query);
        if (results.isEmpty) print('Ничего не найдено.');
        for (final item in results) {
          print(item.describe());
        }
        break;
      case '3':
        final sorted = library.items.toList()..sort();
        for (final b in sorted) {
          print(b.describe());
        }
        break;
      case '4':
        print('\n--- ДЕМОНСТРАЦИЯ ООП ---');
        print('Статус книги: ${ReadingStatus.finished.label}');
        print('Это конец чтения? ${ReadingStatus.finished.isDone}');

        final demoBook = PaperBook(
          title: 'Тестовая',
          author: 'Автор',
          shelf: 'B2',
          status: ReadingStatus.reading,
        );
        print('\nСоздана книга: ${demoBook.describe()}');

        try {
          demoBook.rating = 6.0;
        } catch (e) {
          print('Ошибка сеттера: $e');
        }
        demoBook.rating = 4.5;
        print('Рейтинг: ${demoBook.rating}');

        demoBook.log('Книга создана');
        demoBook.vote(5.0);
        demoBook.vote(4.0);
        print('Средний рейтинг: ${demoBook.averageRating}');

        demoBook.borrow(14);
        print('Выдана?: ${demoBook.isBorrowed}');
        demoBook.giveBack();

        final copyBook = demoBook.copyWith(title: 'Копия');
        print('\nКопия: ${copyBook.title}');

        final b1 = Book(title: 'Тест', author: 'Автор', year: 2000);
        final b2 = Book(title: 'Тест', author: 'Автор', year: 2000);
        print('b1 == b2: ${b1 == b2}');
        print('Размер Set (должен быть 1): ${{b1, b2}.length}');
        break;
      case '5':
        await storage.exportCsv(library.items);
        break;
      case '6':
        stdout.write('Введите запрос для поиска в Open Library: ');
        final queryInput = stdin.readLineSync(encoding: utf8);
        if (queryInput == null || queryInput.trim().isEmpty) break;

        // --- ЗАДАНИЕ 6: Индикатор ожидания ---
        var dots = '';
        Timer? timer;
        stdout.write('Ищем в Open Library');
        timer = Timer.periodic(const Duration(milliseconds: 500), (t) {
          dots += '.';
          stdout.write('.'); // Печатаем точки в одной строке
        });

        try {
          final foundBooks = await openLibraryService.search(
            queryInput.trim(),
            limit: 10,
          );

          timer.cancel(); // Останавливаем таймер
          print(''); // Переход на новую строку после точек

          if (foundBooks.isEmpty) {
            print('Ничего не найдено.');
            break;
          }

          print('\nНайденные книги:');
          for (var i = 0; i < foundBooks.length; i++) {
            print('${i + 1}. ${foundBooks[i].title} — ${foundBooks[i].author}');
          }

          stdout.write('Введите номер для добавления (0 - отмена): ');
          final choiceInput = stdin.readLineSync(encoding: utf8);
          final choice = int.tryParse(choiceInput ?? '') ?? 0;

          if (choice > 0 && choice <= foundBooks.length) {
            library.add(foundBooks[choice - 1]);
            await storage.save(library.items);
            print('Книга добавлена в каталог!');
          }
        } on SocketException {
          timer.cancel();
          print('\nНет соединения с сетью. Работаем с локальным каталогом.');
        } on TimeoutException {
          timer.cancel();
          print('\nСервис не ответил за 10 секунд. Повторите попытку позже.');
        } on FormatException {
          timer.cancel();
          print('\nСервис вернул данные в неожиданном формате.');
        } catch (e) {
          timer.cancel();
          print('\nОшибка сервиса: $e');
        } finally {
          timer.cancel(); // Гарантированная остановка таймера
        }
        break;
      case '7':
        // --- ЗАДАНИЕ 1 и 2: Демонстрация асинхронности ---
        print('\n--- ДЕМОНСТРАЦИЯ 1 (Порядок вывода) ---');
        print('A');
        Future(() => print('B'));
        Future.delayed(Duration.zero, () => print('C'));
        Future.value(0).then((_) => print('D'));
        scheduleMicrotask(() => print('E'));
        print('F');
        // Ожидание, чтобы Future успели выполниться до конца меню
        await Future.delayed(Duration(milliseconds: 100));

        print('\n--- ДЕМОНСТРАЦИЯ 2 (Future и async/await) ---');
        final sw = Stopwatch()..start();
        await slowTask('A', 1);
        await slowTask('B', 1);
        await slowTask('C', 1);
        sw.stop();
        print('Последовательно: ${sw.elapsedMilliseconds} мс');

        sw.reset();
        sw.start();
        await Future.wait([
          slowTask('A', 1),
          slowTask('B', 1),
          slowTask('C', 1),
        ]);
        sw.stop();
        print('Параллельно (Future.wait): ${sw.elapsedMilliseconds} мс');

        try {
          await slowTask('Быстрая', 1).timeout(Duration(milliseconds: 500));
        } on TimeoutException {
          print('Превышено время ожидания (TimeoutException)');
        }
        break;
      case '0':
        running = false;
        break;
      default:
        print('Неизвестная команда');
    }
  }

  await storage.save(library.items);
  print('\nДанные сохранены. Всего записей: ${library.items.length}');
  openLibraryService.dispose();
}

void printMenu() {
  print('\nБИБЛИОТЕКА (ООП)');
  print('1. Показать все');
  print('2. Поиск');
  print('3. Сортировка по названию');
  print('4. Демонстрация ООП');
  print('5. Экспорт в CSV');
  print('6. Поиск в Open Library');
  print('7. Демонстрация Future и async'); // <-- Новый пункт для Заданий 1 и 2
  print('0. Выход');
}
