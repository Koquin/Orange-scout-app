import 'package:flutter_test/flutter_test.dart';
import 'package:orange_scout/util/player_label.dart';

void main() {
  test(
    'abbreviates the first name and keeps the second initial if present',
    () {
      expect(abbreviatePlayerName('Iago José Ramos'), 'Iag J');
      expect(abbreviatePlayerName('Ana Maria'), 'Ana M');
      expect(abbreviatePlayerName(' Li   Silva '), 'Li S');
      expect(abbreviatePlayerName('Rafael'), 'Raf');
      expect(abbreviatePlayerName('A\u0301lvaro Éverton'), 'A\u0301lv É');
      expect(abbreviatePlayerName('  '), '');
    },
  );
}
