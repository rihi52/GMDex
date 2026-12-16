// Combatant cards and condition controls shared by encounter building and play.
//
// Builder cards edit participant quantities/initiative; runtime cards also
// support hit-point expressions and communicate initiative changes upward.
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:gmdex/models/combat.dart';
import 'package:gmdex/models/turn_highlight_preference.dart';
import 'package:gmdex/components/status_button.dart';
import 'package:gmdex/platform/multiview_support.dart';
import 'package:gmdex/components/responsive_layout.dart';

/// Participant controls shown while assembling an encounter.
class BuildCombatantCard extends StatelessWidget {
  final bool isCreature;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback onDelete;
  final ValueChanged<int>? onQuantityChanged;
  final ValueChanged<bool>? onMaskedChanged;
  final ValueChanged<bool>? onAllyChanged;
  final int initiativeRollVersion;

  final Combatant combatant;

  const BuildCombatantCard({
    super.key,
    required this.isCreature,
    required this.combatant,
    this.selected = false,
    this.onTap,
    required this.onDelete,
    this.onQuantityChanged,
    this.onMaskedChanged,
    this.onAllyChanged,
    this.initiativeRollVersion = 0,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = isCreature
        ? (combatant.isAlly ? AppColors.cardAllyFill : AppColors.creatureCard)
        : AppColors.playerCard;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spacingSmall),
      child: ListTile(
        selected: selected,
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(
          horizontal: ResponsiveLayout.isMobilePlatform
              ? AppSpacing.spacingSmall
              : AppSpacing.spacingMedium, // or EdgeInsets.zero
          vertical: ResponsiveLayout.isMobilePlatform
              ? 2
              : AppSpacing.spacingMedium,
        ),
        tileColor: cardColor,
        selectedTileColor: isCreature && combatant.isAlly
            ? cardColor
            : AppColors.cardSelected,
        selectedColor: AppColors.accent,
        subtitle: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: EdgeInsetsGeometry.symmetric(
                    horizontal: ResponsiveLayout.isMobilePlatform
                        ? AppSpacing.spacingSmall
                        : AppSpacing.spacingMedium,
                  ),
                  child: ElevatedButton(
                    onPressed: onDelete,
                    style: ElevatedButton.styleFrom(
                      textStyle: Theme.of(context).textTheme.bodySmall,
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.spacingSmall,
                      ),
                      minimumSize: ResponsiveLayout.isMobilePlatform
                          ? Size(40, 30)
                          : Size(60, 40),
                    ),
                    child: const Icon(Icons.delete),
                  ),
                ),
                Padding(
                  padding: EdgeInsetsGeometry.only(
                    left: AppSpacing.spacingMedium,
                  ),
                  child: SizedBox(
                    width: ResponsiveLayout.isMobilePlatform ? 60 : 75,
                    height: ResponsiveLayout.isMobilePlatform ? 45 : 60,
                    child: TextFormField(
                      key: ValueKey(initiativeRollVersion),
                      maxLines: 1,
                      initialValue: combatant.initiative?.toString() ?? '',
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^-?\d*$')),
                      ],
                      style: Theme.of(context).textTheme.labelSmall,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Init',
                        labelStyle: Theme.of(context).textTheme.labelSmall,
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Initiative is required';
                        }
                        return int.tryParse(value) == null
                            ? 'Invalid initiative'
                            : null;
                      },
                      onChanged: (value) =>
                          combatant.initiative = int.tryParse(value),
                      onSaved: (value) =>
                          combatant.initiative = int.tryParse(value ?? ''),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsGeometry.symmetric(
                      horizontal: AppSpacing.spacingMedium,
                    ),
                    child: Text(
                      combatant.name,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsetsGeometry.only(
                    right: AppSpacing.spacingMedium,
                  ),
                  child: SizedBox(
                    width: ResponsiveLayout.isMobilePlatform ? 60 : 100,
                    height: ResponsiveLayout.isMobilePlatform ? 45 : null,
                    child: TextFormField(
                      maxLines: 1,
                      initialValue: combatant.quantity.toString(),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: Theme.of(context).textTheme.labelSmall,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: ResponsiveLayout.isMobilePlatform
                            ? 'Qty'
                            : 'Quantity',
                        labelStyle: Theme.of(context).textTheme.labelSmall,
                      ),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                          ? 'Quantity is required'
                          : null,
                      onChanged: (value) {
                        final quantity = int.tryParse(value) ?? 0;
                        combatant.quantity = quantity;
                        onQuantityChanged?.call(quantity);
                      },
                      onSaved: (value) =>
                          combatant.quantity = int.tryParse(value!) ?? 0,
                    ),
                  ),
                ),
              ],
            ),
            if (isCreature)
              Row(
                children: [
                  if (supportsMultiViewPlatform) ...[
                    Checkbox(
                      key: const ValueKey('combatant-masked-checkbox'),
                      value: !combatant.isUnmasked,
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: (masked) {
                        if (masked == null) return;
                        combatant.isUnmasked = !masked;
                        onMaskedChanged?.call(masked);
                      },
                    ),
                    const Text('Masked'),
                  ],
                  Expanded(
                    child: _allyControl(combatant, (ally) {
                      combatant.isAlly = ally;
                      onAllyChanged?.call(ally);
                    }),
                  ),
                ],
              ),
            _CombatantStatusSection(combatant: combatant),
          ],
        ),
      ),
    );
  }
}

Widget _allyControl(Combatant combatant, ValueChanged<bool>? onChanged) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Checkbox(
        key: const ValueKey('combatant-ally-checkbox'),
        value: combatant.isAlly,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        onChanged: onChanged == null
            ? null
            : (value) {
                if (value != null) onChanged(value);
              },
      ),
      const Flexible(child: Text('Ally (Not in Calculator)')),
    ],
  );
}

const statuses = {
  'Blinded',
  'Charmed',
  'Deafened',
  'Frightened',
  'Grappled',
  'Incapacitated',
  'Invisible',
  'Paralyzed',
  'Petrified',
  'Poisoned',
  'Prone',
  'Restrained',
  'Stunned',
  'Unconscious',
};

Widget _combatantStatuses(
  Combatant combatant, {
  VoidCallback? onChanged,
  bool readOnly = false,
}) {
  void update(VoidCallback change) {
    change();
    onChanged?.call();
  }

  // Bind each condition button directly to the combatant's mutable state.
  StatusButton status({
    required String label,
    required bool selected,
    required ValueChanged<bool> onChanged,
  }) {
    return StatusButton(
      label: statuses.lookup(label) ?? label,
      initiallySelected: selected,
      onChanged: onChanged,
      enabled: !readOnly,
      fillColor: AppColors.primary,
      height: ResponsiveLayout.isMobilePlatform ? 25 : 30,
    );
  }

  return Wrap(
    runSpacing: AppSpacing.spacingSmall,
    spacing: AppSpacing.spacingSmall,
    children: [
      status(
        label: 'Blinded',
        selected: combatant.isBlinded,
        onChanged: (value) => update(() => combatant.isBlinded = value),
      ),
      status(
        label: 'Charmed',
        selected: combatant.isCharmed,
        onChanged: (value) => update(() => combatant.isCharmed = value),
      ),
      status(
        label: 'Deafened',
        selected: combatant.isDeafened,
        onChanged: (value) => update(() => combatant.isDeafened = value),
      ),
      CountFillButton(
        label: 'Exhaustion',
        tooltip: 'Exhaustion',
        layers: 6,
        initialCount: combatant.exhaustionLevel,
        fillColor: AppColors.primary,
        height: 20,
        onChanged: (value) => update(() => combatant.exhaustionLevel = value),
        enabled: !readOnly,
      ),
      status(
        label: 'Frightened',
        selected: combatant.isFrightened,
        onChanged: (value) => update(() => combatant.isFrightened = value),
      ),
      status(
        label: 'Grappled',
        selected: combatant.isGrappled,
        onChanged: (value) => update(() => combatant.isGrappled = value),
      ),
      status(
        label: 'Incapacitated',
        selected: combatant.isIncapacitated,
        onChanged: (value) => update(() => combatant.isIncapacitated = value),
      ),
      status(
        label: 'Invisible',
        selected: combatant.isInvisible,
        onChanged: (value) => update(() => combatant.isInvisible = value),
      ),
      status(
        label: 'Paralyzed',
        selected: combatant.isParalyzed,
        onChanged: (value) => update(() => combatant.isParalyzed = value),
      ),
      status(
        label: 'Petrified',
        selected: combatant.isPetrified,
        onChanged: (value) => update(() => combatant.isPetrified = value),
      ),
      status(
        label: 'Poisoned',
        selected: combatant.isPoisoned,
        onChanged: (value) => update(() => combatant.isPoisoned = value),
      ),
      status(
        label: 'Prone',
        selected: combatant.isProne,
        onChanged: (value) => update(() => combatant.isProne = value),
      ),
      status(
        label: 'Restrained',
        selected: combatant.isRestrained,
        onChanged: (value) => update(() => combatant.isRestrained = value),
      ),
      status(
        label: 'Stunned',
        selected: combatant.isStunned,
        onChanged: (value) => update(() => combatant.isStunned = value),
      ),
      status(
        label: 'Unconscious',
        selected: combatant.isUnconscious,
        onChanged: (value) => update(() => combatant.isUnconscious = value),
      ),
      status(
        label: 'Disadvantange',
        selected: combatant.isDisAdv,
        onChanged: (value) => update(() => combatant.isDisAdv = value),
      ),
      status(
        label: 'Advantage',
        selected: combatant.isAdv,
        onChanged: (value) => update(() => combatant.isAdv = value),
      ),
      status(
        label: 'Cursed',
        selected: combatant.isCursed,
        onChanged: (value) => update(() => combatant.isCursed = value),
      ),
    ],
  );
}

/// Collapsible list of conditions for one combatant.
class _CombatantStatusSection extends StatefulWidget {
  const _CombatantStatusSection({
    required this.combatant,
    this.onChanged,
    this.readOnly = false,
  });

  final Combatant combatant;
  final VoidCallback? onChanged;
  final bool readOnly;

  @override
  State<_CombatantStatusSection> createState() =>
      _CombatantStatusSectionState();
}

class _CombatantStatusSectionState extends State<_CombatantStatusSection> {
  bool get _hasActiveConditions {
    final combatant = widget.combatant;
    return combatant.exhaustionLevel > 0 ||
        combatant.isBlinded ||
        combatant.isCharmed ||
        combatant.isDeafened ||
        combatant.isFrightened ||
        combatant.isGrappled ||
        combatant.isIncapacitated ||
        combatant.isInvisible ||
        combatant.isParalyzed ||
        combatant.isPetrified ||
        combatant.isPoisoned ||
        combatant.isProne ||
        combatant.isRestrained ||
        combatant.isStunned ||
        combatant.isUnconscious;
  }

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      maintainState: true,
      dense: true,
      tilePadding: EdgeInsets.zero,
      visualDensity: const VisualDensity(vertical: -4),
      minTileHeight: 32,
      childrenPadding: const EdgeInsets.only(bottom: AppSpacing.spacingSmall),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Conditions', style: Theme.of(context).textTheme.bodySmall),
          if (_hasActiveConditions) ...[
            const SizedBox(width: AppSpacing.spacingSmall),
            const Tooltip(
              message: 'Active conditions',
              child: Icon(
                Icons.circle_rounded,
                size: 10,
                color: AppColors.primary,
                semanticLabel: 'Active conditions',
              ),
            ),
          ],
        ],
      ),
      children: [
        _combatantStatuses(
          widget.combatant,
          readOnly: widget.readOnly,
          onChanged: () {
            setState(() {});
            widget.onChanged?.call();
          },
        ),
      ],
    );
  }
}

/// Runtime participant row with hit-point and initiative editing.
class RunCombatantCard extends StatefulWidget {
  final bool isCreature;
  final bool selected;
  final bool isActiveTurn;
  final VoidCallback? onTap;
  final VoidCallback onDelete;
  final ValueChanged<int?> onInitiativeChanged;
  final VoidCallback? onCombatantChanged;
  final bool readOnly;

  final Combatant combatant;

  const RunCombatantCard({
    super.key,
    required this.isCreature,
    required this.combatant,
    this.selected = false,
    this.isActiveTurn = false,
    this.onTap,
    required this.onDelete,
    required this.onInitiativeChanged,
    this.onCombatantChanged,
    this.readOnly = false,
  });

  @override
  State<RunCombatantCard> createState() => _RunCombatantCardState();
}

class _RunCombatantCardState extends State<RunCombatantCard> {
  final _hitPointsFieldKey = GlobalKey<FormFieldState<String>>();
  late final TextEditingController _hitPointsController;

  @override
  void initState() {
    super.initState();
    _hitPointsController = TextEditingController(
      text: (widget.combatant.currentHitPoints ?? widget.combatant.maxHitPoints)
          .toString(),
    );
  }

  @override
  void dispose() {
    _hitPointsController.dispose();
    super.dispose();
  }

  void _setAlly(bool ally) {
    setState(() => widget.combatant.isAlly = ally);
    widget.onCombatantChanged?.call();
  }

  void _normalizeHitPoints() {
    // Resolve a valid expression to one integer before storing it in combat.
    final value = _evaluateHitPointExpression(_hitPointsController.text);
    if (value == null) {
      _hitPointsFieldKey.currentState?.validate();
      return;
    }

    widget.combatant.currentHitPoints = value;
    widget.onCombatantChanged?.call();
    _hitPointsController.value = TextEditingValue(
      text: value.toString(),
      selection: TextSelection.collapsed(offset: value.toString().length),
    );
    _hitPointsFieldKey.currentState?.validate();
  }

  @override
  Widget build(BuildContext context) {
    final cardColor = widget.isCreature
        ? (widget.combatant.isAlly
              ? AppColors.cardAllyFill
              : AppColors.creatureCard)
        : AppColors.playerCard;
    return ValueListenableBuilder<bool>(
      valueListenable: turnHighlightEnabled,
      builder: (context, highlightEnabled, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: ListTile(
          contentPadding: EdgeInsets.symmetric(
            horizontal: ResponsiveLayout.isMobilePlatform
                ? AppSpacing.spacingSmall
                : AppSpacing.spacingMedium, // or EdgeInsets.zero
            vertical: ResponsiveLayout.isMobilePlatform
                ? 2
                : AppSpacing.spacingMedium,
          ),
          selected: widget.selected,
          onTap: widget.onTap,
          visualDensity: const VisualDensity(vertical: -1),
          minVerticalPadding: 0,
          tileColor: cardColor,
          selectedTileColor: cardColor,
          selectedColor: AppColors.accent,
          shape: RoundedRectangleBorder(
            side: BorderSide(
              color: highlightEnabled && widget.isActiveTurn
                  ? AppColors.cardHighlight
                  : Colors.transparent,
              width: 4,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          subtitle: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.spacingSmall,
                    ),
                    child: SizedBox(
                      height: ResponsiveLayout.isMobilePlatform ? 45 : null,
                      width: ResponsiveLayout.isMobilePlatform ? 55 : 75,
                      child: TextFormField(
                        maxLines: 1,
                        readOnly: widget.readOnly,
                        onTap: widget.readOnly ? widget.onTap : null,
                        initialValue: widget.combatant.initiative.toString(),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: Theme.of(context).textTheme.labelSmall,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'Init',
                          labelStyle: Theme.of(context).textTheme.labelSmall,
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Initiative is required'
                            : null,
                        onSaved: widget.readOnly
                            ? null
                            : (value) => widget.combatant.initiative =
                                  int.tryParse(value!) ?? 0,
                        onChanged: widget.readOnly
                            ? null
                            : (value) => widget.onInitiativeChanged(
                                int.tryParse(value),
                              ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.spacingMedium,
                      ),
                      child:
                          !widget.isCreature ||
                              ResponsiveLayout.isMobilePlatform
                          ? Text(
                              widget.combatant.name,
                              style: Theme.of(context).textTheme.bodySmall,
                            )
                          : Align(
                              alignment: Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 275,
                                ),
                                child: TextFormField(
                                  key: const ValueKey('combatant-name-field'),
                                  initialValue: widget.combatant.name,
                                  readOnly: widget.readOnly,
                                  onTap: widget.readOnly ? widget.onTap : null,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: widget.readOnly
                                      ? null
                                      : (name) {
                                          widget.combatant.name = name;
                                          widget.onCombatantChanged?.call();
                                        },
                                  onSaved: widget.readOnly
                                      ? null
                                      : (name) {
                                          if (name != null) {
                                            widget.combatant.name = name;
                                          }
                                        },
                                ),
                              ),
                            ),
                    ),
                  ),
                  if (widget.isCreature && supportsMultiViewPlatform)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.spacingMedium,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Checkbox(
                              key: const ValueKey('combatant-masked-checkbox'),
                              value: !widget.combatant.isUnmasked,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: widget.readOnly
                                  ? null
                                  : (masked) {
                                      if (masked == null) return;
                                      setState(() {
                                        widget.combatant.isUnmasked = !masked;
                                      });
                                      widget.onCombatantChanged?.call();
                                    },
                            ),
                            const Text('Masked'),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(
                      right: AppSpacing.spacingMedium,
                    ),
                    child: SizedBox(
                      height: 50,
                      width: ResponsiveLayout.isMobilePlatform ? 60 : 75,
                      child: TextFormField(
                        key: _hitPointsFieldKey,
                        controller: _hitPointsController,
                        readOnly: widget.readOnly,
                        onTap: widget.readOnly ? widget.onTap : null,
                        maxLines: 1,
                        keyboardType: TextInputType.text,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9+\-]'),
                          ),
                        ],
                        style: Theme.of(context).textTheme.labelSmall,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(),
                          labelText: 'HP',
                          labelStyle: Theme.of(context).textTheme.labelSmall,
                        ),
                        validator: (value) =>
                            _evaluateHitPointExpression(value) == null
                            ? 'Enter a valid HP calculation'
                            : null,
                        onFieldSubmitted: widget.readOnly
                            ? null
                            : (_) => _normalizeHitPoints(),
                        onChanged: widget.readOnly
                            ? null
                            : (value) {
                                final hitPoints = _evaluateHitPointExpression(
                                  value,
                                );
                                if (hitPoints == null) return;
                                widget.combatant.currentHitPoints = hitPoints;
                                widget.onCombatantChanged?.call();
                              },
                        onSaved: widget.readOnly
                            ? null
                            : (value) {
                                final hitPoints = _evaluateHitPointExpression(
                                  value,
                                );
                                if (hitPoints != null) {
                                  widget.combatant.currentHitPoints = hitPoints;
                                  _hitPointsController.text = hitPoints
                                      .toString();
                                  widget.onCombatantChanged?.call();
                                }
                              },
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 35,
                    child: Text(widget.combatant.maxHitPoints.toString()),
                  ),
                ],
              ),
              if (widget.isCreature)
                Row(
                  children: [
                    Expanded(
                      child: _allyControl(
                        widget.combatant,
                        widget.readOnly ? null : _setAlly,
                      ),
                    ),
                  ],
                ),
              _CombatantStatusSection(
                combatant: widget.combatant,
                onChanged: widget.onCombatantChanged,
                readOnly: widget.readOnly,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

int? _evaluateHitPointExpression(String? input) {
  // Parse only signed integer terms joined by + or -; no code evaluation is used.
  final expression = input?.replaceAll(RegExp(r'\s+'), '') ?? '';
  if (expression.isEmpty) return null;

  var index = 0;
  var sign = 1;
  if (expression[index] == '+' || expression[index] == '-') {
    if (expression[index] == '-') sign = -1;
    index++;
  }

  final firstNumberStart = index;
  while (index < expression.length && _isDigit(expression.codeUnitAt(index))) {
    index++;
  }
  if (firstNumberStart == index) return null;
  var total = sign * int.parse(expression.substring(firstNumberStart, index));

  while (index < expression.length) {
    final operator = expression[index];
    if (operator != '+' && operator != '-') return null;
    index++;

    final numberStart = index;
    while (index < expression.length &&
        _isDigit(expression.codeUnitAt(index))) {
      index++;
    }
    if (numberStart == index) return null;

    final operand = int.parse(expression.substring(numberStart, index));
    total += operator == '+' ? operand : -operand;
  }
  return total;
}

bool _isDigit(int character) => character >= 48 && character <= 57;

class PlayerFacingCombatantCard extends StatelessWidget {
  final bool selected;
  final bool isActiveTurn;
  final VoidCallback? onTap;
  final VoidCallback onDelete;
  final ValueChanged<int?> onInitiativeChanged;

  final Combatant combatant;

  const PlayerFacingCombatantCard({
    super.key,
    required this.combatant,
    this.selected = false,
    this.isActiveTurn = false,
    this.onTap,
    required this.onDelete,
    required this.onInitiativeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spacingSmall),
      child: ListTile(
        selected: selected,
        onTap: onTap,
        tileColor: AppColors.cardBackground,
        selectedTileColor: AppColors.cardSelected,
        selectedColor: AppColors.accent,
        subtitle: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Padding(
                //   padding: EdgeInsetsGeometry.symmetric(
                //     horizontal: AppSpacing.spacingMedium,
                //   ),
                //   child: ElevatedButton(
                //     onPressed: onDelete,
                //     style: ElevatedButton.styleFrom(
                //       textStyle: Theme.of(context).textTheme.bodySmall,
                //       padding: EdgeInsets.symmetric(
                //         horizontal: AppSpacing.spacingSmall,
                //       ),
                //       minimumSize: Size(60, 40),
                //     ),
                //     child: const Icon(Icons.delete),
                //   ),
                // ),
                Padding(
                  padding: EdgeInsetsGeometry.only(
                    left: AppSpacing.spacingMedium,
                  ),
                  child: SizedBox(
                    width: 75,
                    child: TextField(
                      maxLines: 1,
                      readOnly: true,
                      controller: TextEditingController(
                        text: combatant.initiative.toString(),
                      ),
                      style: Theme.of(context).textTheme.labelSmall,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: 'Inititiative',
                        labelStyle: Theme.of(context).textTheme.labelSmall,
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsGeometry.symmetric(
                      horizontal: AppSpacing.spacingMedium,
                    ),
                    child: Text(
                      combatant.name,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsetsGeometry.only(
                    right: AppSpacing.spacingMedium,
                  ),
                  child: SizedBox(width: 75),
                ),
              ],
            ),
            _CombatantStatusSection(combatant: combatant),
          ],
        ),
      ),
    );
  }
}
