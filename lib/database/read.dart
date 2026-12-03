// Legacy JSON bestiary loading and conversion helpers.
//
// New imports should use the normalized importer; these parsing functions
// remain useful for turning bundled bestiary-format entries into domain data.
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:gmdex/models/creature.dart';
import 'package:gmdex/components/creature_calculations.dart';

/// Loads the bundled monster JSON document.
Future<dynamic> loadMonsters() async {
  final jsonString = await rootBundle.loadString(
    'assets/bestiary-srd-filtered.json',
  );
  return jsonDecode(jsonString);
}

/// Abbreviations in the source data mapped to their display names.
const sizeNames = {
  'T': 'Tiny',
  'S': 'Small',
  'M': 'Medium',
  'L': 'Large',
  'H': 'Huge',
  'G': 'Gargantuan',
};

/// Alignment abbreviations mapped to the words shown in the UI.
const alignmentNames = {
  'L': 'Lawful',
  'N': 'Neutral',
  'C': 'Chaotic',
  'G': 'Good',
  'E': 'Evil',
  'U': 'Unaligned',
  'A': 'Any',
};

/// Converts one source-format monster map into the app's creature model.
Creature parseCreature(
  Map<String, dynamic> data,
  Map<String, dynamic> legendaryGroups,
) {
  final skills = data['skill'] ?? {};
  final save = data['save'] ?? {};
  final spells = data['spellcasting'] ?? {};
  final lgRef = data['legendaryGroup'];
  final group = lgRef != null
      ? legendaryGroups['${lgRef['name']}_${lgRef['source']}']
      : null;
  final rawSize = data['size'];
  final size = rawSize is List && rawSize.isNotEmpty
      ? rawSize.first.toString()
      : rawSize is String && rawSize.isNotEmpty
      ? rawSize
      : 'Unknown';

  return Creature(
    name: data['name'],
    size: sizeNames[size] ?? size,
    type: data['type'] is String
        ? data['type']
        : (data['type']?['type'] ?? 'Unknown'),
    alignment:
        (data['alignment'] as List?)
            ?.map((a) => alignmentNames[a] ?? a)
            .join(' ') ??
        'Unaligned',
    armorClass: CreatureArmorClass(
      ac: data['ac'][0] is int ? data['ac'][0] : data['ac'][0]['ac'] ?? 0,
      type: data['ac'][0] is int
          ? 'Natural'
          : (data['ac'][0]['from'] as List?)?.first ?? 'Unknown',
    ),
    hitPoints: data['hp']['average'],
    hitPointFormula: data['hp']['formula'] ?? '',
    challengeRating: data['cr'] is Map
        ? CreatureCR(
            cr: data['cr']['cr'],
            lair: data['cr']['lair'],
            coven: data['cr']['coven'],
            xpOverride: data['cr']['xp'],
          )
        : CreatureCR(cr: data['cr']?.toString() ?? '0'),
    speed: CreatureSpeed(
      //walk: data['speed']['walk'] ?? 0,
      walk: data['speed']['walk'] == null
          ? 0
          : data['speed']['walk'] is int
          ? data['speed']['walk']
          : data['speed']['walk']['number'] ?? 0,
      burrow: data['speed']['burrow'] ?? 0,
      fly: data['speed']['fly'] == null
          ? 0
          : data['speed']['fly'] is int
          ? data['speed']['fly']
          : data['speed']['fly']['number'] ?? 0,
      climb: data['speed']['climb'] ?? 0,
      swim: data['speed']['swim'] ?? 0,
    ),
    proficiencyBonus: proficiencyBonusCalc(
      tryParseFraction(
            (data['cr'] is Map ? data['cr']['cr'] : data['cr']).toString(),
          ) ??
          0,
    ).toDouble(),
    abilityScores: CreatureAbilityScores(
      strength: data['str'],
      strengthModifier: ((data['str'] - 10) / 2).floor(),
      dexterity: data['dex'],
      dexterityModifier: ((data['dex'] - 10) / 2).floor(),
      constitution: data['con'],
      constitutionModifier: ((data['con'] - 10) / 2).floor(),
      intelligence: data['int'],
      intelligenceModifier: ((data['int'] - 10) / 2).floor(),
      wisdom: data['wis'],
      wisdomModifier: ((data['wis'] - 10) / 2).floor(),
      charisma: data['cha'],
      charismaModifier: ((data['cha'] - 10) / 2).floor(),
    ),
    skills: CreatureSkills(
      athletics: skills['athletics']?.toString(),
      isAthleticsProf: skills['athletics']?.toString().isNotEmpty ?? false,
      acrobatics: skills['acrobatics']?.toString(),
      isAcrobaticsProf: skills['acrobatics']?.toString().isNotEmpty ?? false,
      sleightOfHand: skills['sleightOfHand']?.toString(),
      isSleightOfHandProf:
          skills['sleightOfHand']?.toString().isNotEmpty ?? false,
      stealth: skills['stealth']?.toString(),
      isStealthProf: skills['stealth']?.toString().isNotEmpty ?? false,
      arcana: skills['arcana']?.toString(),
      isArcanaProf: skills['arcana']?.toString().isNotEmpty ?? false,
      history: skills['history']?.toString(),
      isHistoryProf: skills['history']?.toString().isNotEmpty ?? false,
      investigation: skills['investigation']?.toString(),
      isInvestigationProf:
          skills['investigation']?.toString().isNotEmpty ?? false,
      nature: skills['nature']?.toString(),
      isNatureProf: skills['nature']?.toString().isNotEmpty ?? false,
      religion: skills['religion']?.toString(),
      isReligionProf: skills['religion']?.toString().isNotEmpty ?? false,
      animalHandling: skills['animalHandling']?.toString(),
      isAnimalHandlingProf:
          skills['animalHandling']?.toString().isNotEmpty ?? false,
      insight: skills['insight']?.toString(),
      isInsightProf: skills['insight']?.toString().isNotEmpty ?? false,
      medicine: skills['medicine']?.toString(),
      isMedicineProf: skills['medicine']?.toString().isNotEmpty ?? false,
      perception: skills['perception']?.toString(),
      isPerceptionProf: skills['perception']?.toString().isNotEmpty ?? false,
      survival: skills['survival']?.toString(),
      isSurvivalProf: skills['survival']?.toString().isNotEmpty ?? false,
      deception: skills['deception']?.toString(),
      isDeceptionProf: skills['deception']?.toString().isNotEmpty ?? false,
      intimidation: skills['intimidation']?.toString(),
      isIntimidationProf:
          skills['intimidation']?.toString().isNotEmpty ?? false,
      performance: skills['performance']?.toString(),
      isPerformanceProf: skills['performance']?.toString().isNotEmpty ?? false,
      persuasion: skills['persuasion']?.toString(),
      isPersuasionProf: skills['persuasion']?.toString().isNotEmpty ?? false,
    ),
    senses: (data['senses'] as List?)?.join(', ') ?? '',
    languages: (data['languages'] as List?)?.join(', ') ?? '',
    savingThrows: CreatureSavingThrows(
      strength: int.tryParse(save['str']?.toString() ?? ''),
      dexterity: int.tryParse(save['dex']?.toString() ?? ''),
      constitution: int.tryParse(save['con']?.toString() ?? ''),
      intelligence: int.tryParse(save['int']?.toString() ?? ''),
      wisdom: int.tryParse(save['wis']?.toString() ?? ''),
      charisma: int.tryParse(save['cha']?.toString() ?? ''),
      isStrProf: false,
      isDexProf: false,
      isConProf: false,
      isIntProf: false,
      isWisProf: false,
      isChaProf: false,
    ),
    spellCasting: spells == null || spells.isEmpty
        ? null
        : () {
            final innateBlock = (spells as List)
                .cast<Map<String, dynamic>>()
                .where((s) => s['name'] == 'Innate Spellcasting')
                .firstOrNull;

            final preparedBlock = (spells)
                .cast<Map<String, dynamic>>()
                .where((s) => s['name'] != 'Innate Spellcasting')
                .firstOrNull;

            return CreatureSpellcasting(
              name: preparedBlock?['name'] ?? innateBlock?['name'] ?? '',
              headerEntries: parseEntries(
                (preparedBlock ?? innateBlock)!['headerEntries'] as List,
              ),
              footerEntries:
                  (preparedBlock ?? innateBlock)?['footerEntries'] == null
                  ? null
                  : parseEntries(
                      (preparedBlock ?? innateBlock)!['footerEntries'] as List,
                    ),
              ability: (preparedBlock ?? innateBlock)?['ability'] ?? '',
              spells: preparedBlock?['spells'] == null
                  ? null
                  : (preparedBlock!['spells'] as Map<String, dynamic>).map(
                      (key, value) => MapEntry(
                        int.parse(key),
                        SpellLevel(
                          slots: value['slots'] ?? 0,
                          spells: (value['spells'] as List)
                              .map((s) => parseEntries([s]))
                              .toList(),
                        ),
                      ),
                    ),
              innateSpell: innateBlock == null
                  ? null
                  : {
                      if (innateBlock['will'] != null)
                        'will': (innateBlock['will'] as List)
                            .map((s) => parseEntries([s]))
                            .toList(),
                      if (innateBlock['daily'] != null)
                        ...(innateBlock['daily'] as Map<String, dynamic>).map(
                          (key, value) => MapEntry(
                            key,
                            (value as List)
                                .map((s) => parseEntries([s]))
                                .toList(),
                          ),
                        ),
                    },
            );
          }(),
    actions: [
      for (final (key, type) in [
        ('action', ActionType.action),
        ('legendary', ActionType.legendary),
        ('bonus', ActionType.bonusAction),
        ('reaction', ActionType.reaction),
        ('special', ActionType.special),
        ('villain', ActionType.villainAction),
      ])
        if (data[key] != null)
          ...List<CreatureAction>.from(
            (data[key] as List).map(
              (action) => CreatureAction(
                name: parseEntries([action['name']]),
                description: parseEntries(action['entries'] as List),
                type: type,
              ),
            ),
          ),
      if (group?['lairActions'] != null)
        CreatureAction(
          name: '',
          description: parseEntries(
            (group!['lairActions'] as List).where((e) => e is! String).toList(),
          ),
          type: ActionType.lair,
        ),
    ],
    traits: List<CreatureTrait>.from(
      (data['trait'] as List? ?? []).map(
        (trait) => CreatureTrait(
          name: trait['name'],
          description: parseEntries(trait['entries'] as List),
        ),
      ),
    ),
    regionalEffect: group?['regionalEffects'] == null
        ? null
        : _parseRegionalEffect(group!['regionalEffects'] as List),
    id: 1,
  );
}

CreatureRegionalEffect _parseRegionalEffect(List entries) {
  return CreatureRegionalEffect(
    blurb: parseEntries([entries.whereType<String>().first]),
    bulletPoints:
        (entries.firstWhere(
                  (e) => e is Map && e['type'] == 'list',
                  orElse: () => {'items': []},
                )['items']
                as List)
            .map(
              (item) => item is String
                  ? parseEntries([item])
                  : parseEntries([item.toString()]),
            )
            .toList(),
    blurbEnd: entries.whereType<String>().length > 1
        ? parseEntries([entries.whereType<String>().last])
        : null,
  );
}

String parseEntries(List entries) {
  final parts = <String>[];

  // CHANGED: recursive, so nested entries and tables aren't skipped
  void visit(dynamic entry) {
    if (entry is String) {
      parts.add(entry);
    } else if (entry is List) {
      entry.forEach(visit);
    } else if (entry is Map && entry['type'] == 'list') {
      for (final item in entry['items'] as List) {
        if (item is String) {
          parts.add('• $item\n');
        } else if (item is Map && item['type'] == 'item') {
          final body =
              item['entry'] ?? (item['entries'] as List?)?.join(' ') ?? '';
          parts.add('• ${item['name']} $body\n');
        } else {
          visit(item);
        }
      }
    } else if (entry is Map && entry['type'] == 'table') {
      final rows = [
        if (entry['colLabels'] != null) entry['colLabels'],
        ...?entry['rows'] as List?,
      ];
      for (final row in rows) {
        final cells = (row is Map ? row['row'] : row) as List;
        parts.add(cells
            .map((c) => c is Map ? c['entry'] ?? '' : c)
            .join(' | '));
      }
    } else if (entry is Map) {
      if (entry['name'] != null) parts.add('${entry['name']}.');
      visit(entry['entry'] ?? entry['entries']);
    }
  }

  visit(entries);
  String text = parts.join('\n');

  // Attack types
  text = text.replaceAll('{@atk mw}', 'Melee Weapon Attack:');
  text = text.replaceAll('{@atk rw}', 'Ranged Weapon Attack:');
  text = text.replaceAll('{@atk mw,rw}', 'Melee or Ranged Weapon Attack:');
  text = text.replaceAll('{@atk ms}', 'Melee Spell Attack:');
  text = text.replaceAll('{@atk rs}', 'Ranged Spell Attack:');
  text = text.replaceAll('{@atk ms,rs}', 'Melee or Ranged Spell Attack:');

  // DC
  text = text.replaceAllMapped(
    RegExp(r'\{@dc (\d+)\}'),
    (match) => 'DC ${match.group(1)}',
  );

  // CHANGED: allows negative hit bonuses
  text = text.replaceAllMapped(RegExp(r'\{@hit (-?\d+)\}'), (match) {
    final bonus = match.group(1)!;
    return bonus.startsWith('-') ? bonus : '+$bonus';
  });

  // CHANGED: scaled dice show the per-level increase (third field)
  text = text.replaceAllMapped(
    RegExp(r'\{@scale(?:dice|damage) [^|}]*\|[^|}]*\|([^|}]+)[^}]*\}'),
    (match) => match.group(1)!,
  );

  // CHANGED: works even when no number follows
  text = text.replaceAll('{@h}', 'Hit: ');

  text = text.replaceAllMapped(
    RegExp(r'\{@recharge (\d+)-(\d+)\}'),
    (match) => 'Recharge ${match.group(1)}-${match.group(2)}',
  );

  text = text.replaceAll('{@recharge}', 'Recharge 6');

  // CHANGED: 4 means 4-6
  text = text.replaceAllMapped(RegExp(r'\{@recharge (\d+)\}'), (match) {
    final min = match.group(1)!;
    return min == '6' ? 'Recharge 6' : 'Recharge $min-6';
  });

  // CHANGED: one rule for all other tags, handling pipes and nesting
  final tag = RegExp(r'\{@(\w+) ([^{}]*)\}');
  while (tag.hasMatch(text)) {
    text = text.replaceAllMapped(tag, (match) {
      final name = match.group(1)!;
      final fields = match.group(2)!.split('|');
      final index = switch (name) {
        'dice' || 'damage' => 1,
        'quickref' => 4,
        'filter' || 'book' || 'adventure' => 0,
        _ => 2,
      };
      return fields.length > index && fields[index].isNotEmpty
          ? fields[index]
          : fields.first;
    });
  }

  return text;
}

// String parseEntries(List entries) {
//   final parts = <String>[];
//   for (final entry in entries) {
//     if (entry is String) {
//       parts.add(entry);
//     } else if (entry is Map && entry['type'] == 'list') {
//       for (final item in entry['items'] as List) {
//         if (item is String) {
//           parts.add('• $item\n');
//         } else if (item is Map && item['type'] == 'item') {
//           parts.add('• ${item['name']} ${item['entry']}\n');
//         }
//       }
//     }
//   }
//   String text = parts.join('\n');

//   // Attack types
//   text = text.replaceAll('{@atk mw}', 'Melee Weapon Attack:');
//   text = text.replaceAll('{@atk rw}', 'Ranged Weapon Attack:');
//   text = text.replaceAll('{@atk mw,rw}', 'Melee or Ranged Weapon Attack:');
//   text = text.replaceAll('{@atk ms}', 'Melee Spell Attack:');
//   text = text.replaceAll('{@atk rs}', 'Ranged Spell Attack:');

//   // DC
//   text = text.replaceAllMapped(
//     RegExp(r'\{@dc (\d+)\}'),
//     (match) => 'DC ${match.group(1)}',
//   );

//   // Hit bonus
//   text = text.replaceAllMapped(
//     RegExp(r'\{@hit (\d+)\}'),
//     (match) => '+${match.group(1)}',
//   );

//   // Scaled dice markup stores the displayed dice before its scaling data.
//   text = text.replaceAllMapped(
//     RegExp(r'\{@scaledice ([^|}]+)(?:\|[^}]*)?\}'),
//     (match) => match.group(1)!.trim(),
//   );

//   // Hit result
//   text = text.replaceAllMapped(
//     RegExp(r'\{@h\}(\d+)'),
//     (match) => 'Hit: ${match.group(1)}',
//   );

//   // Dice and damage
//   text = text.replaceAllMapped(
//     RegExp(r'\{@dice ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );
//   text = text.replaceAllMapped(
//     RegExp(r'\{@damage ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );

//   // Conditions, skills, spells, creatures, items, actions
//   text = text.replaceAllMapped(
//     RegExp(r'\{@condition ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );
//   text = text.replaceAllMapped(
//     RegExp(r'\{@skill ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );
//   text = text.replaceAllMapped(
//     RegExp(r'\{@spell ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );
//   text = text.replaceAllMapped(
//     RegExp(r'\{@creature ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );
//   text = text.replaceAllMapped(
//     RegExp(r'\{@item ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );
//   text = text.replaceAllMapped(
//     RegExp(r'\{@action ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );

//   text = text.replaceAllMapped(
//     RegExp(r'\{@quickref ([^|]+)\|\|[^}]*\}'),
//     (match) => match.group(1)!,
//   );

//   text = text.replaceAllMapped(
//     RegExp(r'\{@recharge (\d+)-(\d+)\}'),
//     (match) => 'Recharge ${match.group(1)}-${match.group(2)}',
//   );

//   text = text.replaceAll('{@recharge}', 'Recharge 6');

//   text = text.replaceAllMapped(RegExp(r'\{@recharge (\d+)\}'), (match) {
//     final min = int.parse(match.group(1)!);
//     return 'Recharge $min-${min + 1}';
//   });

//   // Catch-all for any remaining {@tag content} patterns
//   text = text.replaceAllMapped(
//     RegExp(r'\{@\w+ ([^}]+)\}'),
//     (match) => match.group(1)!,
//   );

//   return text;
// }
