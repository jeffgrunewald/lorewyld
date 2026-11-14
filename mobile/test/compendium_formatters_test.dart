// Compendium display lines derived from structured content fields —
// armor AC, spell range, and class skill choices.

import 'package:flutter_test/flutter_test.dart';

import 'package:lorewyld/compendium/categories.dart';

void main() {
  group('armorClassText', () {
    test('renders capped, uncapped, flat, and shield AC', () {
      final rows = [
        {
          'category': 'medium',
          'ac_base': 14,
          'ac_add_dexmod': true,
          'ac_cap_dexmod': 2,
        },
        {'category': 'light', 'ac_base': 11, 'ac_add_dexmod': true},
        {'category': 'heavy', 'ac_base': 18, 'ac_add_dexmod': false},
        {'category': 'shield', 'ac_base': 2, 'ac_add_dexmod': false},
      ];

      final lines = rows.map(armorClassText).toList();

      expect(lines, [
        '14 + Dex modifier (max 2)',
        '11 + Dex modifier',
        '18',
        '+2',
      ]);
    });

    test('is null without a base AC', () {
      final line = armorClassText({'category': 'light'});

      expect(line, isNull);
    });
  });

  group('spellRangeText', () {
    test('renders kinds, feet, and miles', () {
      final rows = [
        {'range': 0, 'range_unit': 'self'},
        {'range': 0, 'range_unit': 'touch'},
        {'range': 60, 'range_unit': 'feet'},
        {'range': 5280, 'range_unit': 'feet'},
        {'range': 2640000, 'range_unit': 'feet'},
        {'range': 1, 'range_unit': 'miles'},
        {'range': 150, 'range_unit': 'miles'},
      ];

      final lines = rows.map(spellRangeText).toList();

      expect(lines, [
        'Self',
        'Touch',
        '60 feet',
        '1 mile',
        '500 miles',
        '1 mile',
        '150 miles',
      ]);
    });

    test('prefers range_text when the record carries one', () {
      final line = spellRangeText({
        'range': 0,
        'range_unit': 'feet',
        'range_text': 'Self (60-foot radius)',
      });

      expect(line, 'Self (60-foot radius)');
    });
  });

  group('skillChoiceText', () {
    test('title-cases skills and joins with a serial comma', () {
      final line = skillChoiceText({
        'choose': 2,
        'from': ['animal handling', 'athletics', 'sleight of hand'],
      });

      expect(
        line,
        'Choose two from Animal Handling, Athletics, and Sleight of Hand',
      );
    });

    test('is null for an empty choice', () {
      final line = skillChoiceText({'choose': 0, 'from': <String>[]});

      expect(line, isNull);
    });
  });
}
