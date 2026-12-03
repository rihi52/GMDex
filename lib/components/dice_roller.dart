import 'dart:math';

final Random _random = Random();

int diceRoller({required int diceSize, int? modifier, int? proficiencyBonus}) {
  int rolled = _random.nextInt(diceSize) + 1;
  if (modifier != null) rolled = rolled + modifier;
  if (proficiencyBonus != null) rolled = rolled + proficiencyBonus;
  return rolled;
}
