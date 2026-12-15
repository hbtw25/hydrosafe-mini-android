import 'dart:io';

import 'package:hydrosafe_mini/api.dart';

Future<void> main() async {
  final token = stdin.readLineSync()!;
  final api = TankApi();
  try {
    final batch = await api.fetch(token, 0);
    stdout.writeln('GET OK, records: ${batch.items.length}');
    try {
      await api.send(token, 'invalid');
    } on UserError catch (e) {
      stdout.writeln(e.message);
    }
  } finally {
    api.close();
  }
}
