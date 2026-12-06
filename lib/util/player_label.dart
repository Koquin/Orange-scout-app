import 'package:characters/characters.dart';

String abbreviatePlayerName(String fullName) {
  final name = fullName.trim();
  if (name.isEmpty) return '';

  final parts = name.split(RegExp(r'\s+'));
  final firstName = parts.first.characters.take(3).join();
  return parts.length == 1
      ? firstName
      : '$firstName ${parts[1].characters.first}';
}
