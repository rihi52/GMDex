// Form for creating or editing a creature's nested stat-block data.
//
// Input is collected into a CreatureDraft, validated, then converted to the
// immutable creature model expected by the page's persistence callback.
import 'package:flutter/material.dart';
import 'package:gmdex/components/responsive_layout.dart';
import 'package:flutter/services.dart';
import 'package:gmdex/models/creature.dart';
import 'package:gmdex/models/creature_draft.dart';
import 'package:gmdex/theme/apptheme.dart';
import 'package:gmdex/components/statblock.dart';
import 'package:gmdex/components/creature_calculations.dart';
import 'package:gmdex/components/dividers.dart';

/// Builds an editable stat block, optionally prefilled from an existing one.
class StatblockEditorForm extends StatefulWidget {
  const StatblockEditorForm({
    super.key,
    this.creature,
    this.onSubmit,
    this.isEditing = false,
  });

  final Creature? creature;
  final void Function(Creature)? onSubmit;
  final bool isEditing;

  @override
  State<StatblockEditorForm> createState() => _StatblockEditorForm();
}

class _StatblockEditorForm extends State<StatblockEditorForm> {
  final _formKey = GlobalKey<FormState>();

  late final CreatureDraft _draft;
  late final TextEditingController _nameController;
  final _multiattackDescriptionController = TextEditingController();
  CreatureActionDraft? _multiattackAction;
  CreatureActionDraft? _generatedMultiattackAction;
  String? _generatedMultiattackDescription;
  bool isStrChecked = false;
  bool isDexChecked = false;
  bool isConChecked = false;
  bool isIntChecked = false;
  bool isWisChecked = false;
  bool isChaChecked = false;

  bool isAcrobatics = false;
  bool isAnimalHandling = false;
  bool isArcana = false;
  bool isAthletics = false;
  bool isDeception = false;
  bool isHistory = false;
  bool isInsight = false;
  bool isIntimidation = false;
  bool isInvestigation = false;
  bool isMedicine = false;
  bool isNature = false;
  bool isPerception = false;
  bool isPerformance = false;
  bool isPersuasion = false;
  bool isReligion = false;
  bool isSleightHand = false;
  bool isStealth = false;
  bool isSurvival = false;

  double smallBoxWidth = 150;
  double checkBoxWidth = 50;
  double checkBoxTableHeight = 400;
  double columnWidth = 150 * 2;

  double buttonWidth = 30;
  double buttonHeight = 35;

  @override
  void initState() {
    super.initState();

    // Initialize nested sections from the existing model, with defaults for
    // new creatures so the form can always build a complete draft.
    final traits = widget.creature?.traits ?? const <CreatureTrait>[];
    final actions = widget.creature?.actions ?? const <CreatureAction>[];
    final spellcasting = widget.creature?.spellCasting;
    final armorClass = widget.creature?.armorClass;
    final challengeRating = widget.creature?.challengeRating;
    final abilityScore = widget.creature?.abilityScores;
    final savingThrows = widget.creature?.savingThrows;
    final skills = widget.creature?.skills;

    isStrChecked = savingThrows?.isStrProf ?? false;
    isDexChecked = savingThrows?.isDexProf ?? false;
    isConChecked = savingThrows?.isConProf ?? false;
    isIntChecked = savingThrows?.isIntProf ?? false;
    isWisChecked = savingThrows?.isWisProf ?? false;
    isChaChecked = savingThrows?.isChaProf ?? false;

    isAcrobatics = skills?.isAcrobaticsProf ?? false;
    isAnimalHandling = skills?.isAnimalHandlingProf ?? false;
    isArcana = skills?.isArcanaProf ?? false;
    isAthletics = skills?.isAthleticsProf ?? false;
    isDeception = skills?.isDeceptionProf ?? false;
    isHistory = skills?.isHistoryProf ?? false;
    isInsight = skills?.isInsightProf ?? false;
    isIntimidation = skills?.isIntimidationProf ?? false;
    isInvestigation = skills?.isInvestigationProf ?? false;
    isMedicine = skills?.isMedicineProf ?? false;
    isNature = skills?.isNatureProf ?? false;
    isPerception = skills?.isPerceptionProf ?? false;
    isPerformance = skills?.isPerformanceProf ?? false;
    isPersuasion = skills?.isPersuasionProf ?? false;
    isReligion = skills?.isReligionProf ?? false;
    isSleightHand = skills?.isSleightOfHandProf ?? false;
    isStealth = skills?.isStealthProf ?? false;
    isSurvival = skills?.isSurvivalProf ?? false;

    _draft = CreatureDraft(
      armorClass: CreatureArmorClassDraft(
        ac: armorClass?.ac,
        type: armorClass?.type ?? '',
      ),
      damageVulnerable: widget.creature?.damageVulnerable,
      damageResist: widget.creature?.damageResist,
      damageImmune: widget.creature?.damageImmune,
      conditionImmune: widget.creature?.conditionImmune,
      challengeRating: CreatureCRDraft(cr: challengeRating?.cr ?? ''),
      abilityScores: CreatureAbilityScoresDraft(
        strength: abilityScore?.strength ?? 10,
        strengthModifier: abilityScore?.strengthModifier ?? 0,
        dexterity: abilityScore?.dexterity ?? 10,
        dexterityModifier: abilityScore?.dexterityModifier ?? 0,
        constitution: abilityScore?.constitution ?? 10,
        constitutionModifier: abilityScore?.constitutionModifier ?? 0,
        intelligence: abilityScore?.intelligence ?? 10,
        intelligenceModifier: abilityScore?.intelligenceModifier ?? 0,
        wisdom: abilityScore?.wisdom ?? 10,
        wisdomModifier: abilityScore?.wisdomModifier ?? 0,
        charisma: abilityScore?.charisma ?? 10,
        charismaModifier: abilityScore?.charismaModifier ?? 0,
      ),
      savingThrows: CreatureSavingThrowsDraft(
        strength: savingThrows?.strength,
        dexterity: savingThrows?.dexterity,
        constitution: savingThrows?.constitution,
        intelligence: savingThrows?.intelligence,
        wisdom: savingThrows?.wisdom,
        charisma: savingThrows?.charisma,
        isStrProf: savingThrows?.strength != null,
        isDexProf: savingThrows?.dexterity != null,
        isConProf: savingThrows?.constitution != null,
        isIntProf: savingThrows?.intelligence != null,
        isWisProf: savingThrows?.wisdom != null,
        isChaProf: savingThrows?.charisma != null,
      ),
      skills: CreatureSkillsDraft(
        athletics: skills?.athletics,
        isAthleticsProf: isAthletics,
        acrobatics: skills?.acrobatics,
        isAcrobaticsProf: isAcrobatics,
        sleightOfHand: skills?.sleightOfHand,
        isSleightOfHandProf: isSleightHand,
        stealth: skills?.stealth,
        isStealthProf: isStealth,
        arcana: skills?.arcana,
        isArcanaProf: isArcana,
        history: skills?.history,
        isHistoryProf: isHistory,
        investigation: skills?.investigation,
        isInvestigationProf: isInvestigation,
        nature: skills?.nature,
        isNatureProf: isNature,
        religion: skills?.religion,
        isReligionProf: isReligion,
        animalHandling: skills?.animalHandling,
        isAnimalHandlingProf: isAnimalHandling,
        insight: skills?.insight,
        isInsightProf: isInsight,
        medicine: skills?.medicine,
        isMedicineProf: isMedicine,
        perception: skills?.perception,
        isPerceptionProf: isPerception,
        persuasion: skills?.persuasion,
        isPersuasionProf: isPersuasion,
        survival: skills?.survival,
        isSurvivalProf: isSurvival,
        deception: skills?.deception,
        isDeceptionProf: isDeception,
        intimidation: skills?.intimidation,
        isIntimidationProf: isIntimidation,
        performance: skills?.performance,
        isPerformanceProf: isPerformance,
      ),
      traits: traits
          .map(
            (trait) => CreatureTraitDraft(
              name: trait.name,
              description: trait.description,
            ),
          )
          .toList(),
      actions: actions
          .map(
            (action) => CreatureActionDraft(
              name: action.name,
              description: action.description,
              type: action.type,
            ),
          )
          .toList(),
      speed: CreatureSpeedDraft(
        walk: widget.creature?.speed.walk,
        fly: widget.creature?.speed.fly,
        climb: widget.creature?.speed.climb,
        swim: widget.creature?.speed.swim,
        burrow: widget.creature?.speed.burrow,
      ),
      spellCasting: CreatureSpellcastingDraft(
        name: spellcasting?.name ?? '',
        headerEntries: spellcasting?.headerEntries ?? '',
        footerEntries: spellcasting?.footerEntries,
        ability: spellcasting?.ability ?? '',
        spells: {
          for (var level = 0; level <= 9; level++)
            level: SpellLevelDraft(
              slots: spellcasting?.spells?[level]?.slots,
              spells: List<String>.of(
                spellcasting?.spells?[level]?.spells ?? const <String>[],
              ),
            ),
        },
        innateSpell:
            spellcasting?.innateSpell?.map(
              (uses, spells) => MapEntry(uses, List<String>.of(spells)),
            ) ??
            {},
      ),
    );
    _nameController = TextEditingController(
      text: widget.creature == null
          ? ''
          : widget.isEditing
          ? widget.creature!.name
          : '${widget.creature!.name} (Copy)',
    )..addListener(_updateMultiattackDescription);
    _multiattackAction = _draft.actions!
        .where(
          (action) =>
              action.type == ActionType.action &&
              action.name.trim().toLowerCase() == 'multiattack',
        )
        .firstOrNull;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _multiattackDescriptionController.dispose();
    super.dispose();
  }

  String _multiattackDescription() {
    final name = _nameController.text.trim();
    return 'The ${name.isEmpty ? 'NAME' : name} makes two attacks, '
        'two ATTACK attacks, or one of each.';
  }

  void _updateMultiattackDescription() {
    if (_generatedMultiattackAction == null ||
        _multiattackDescriptionController.text !=
            _generatedMultiattackDescription) {
      return;
    }
    final description = _multiattackDescription();
    _generatedMultiattackDescription = description;
    _multiattackDescriptionController.text = description;
  }

  void _setMultiattack(bool enabled) {
    setState(() {
      if (enabled) {
        final description = _multiattackDescription();
        final action = CreatureActionDraft(
          name: 'Multiattack',
          description: description,
          type: ActionType.action,
        );
        final actions = _draft.actions!;
        final firstAction = actions.indexWhere(
          (existing) => existing.type == ActionType.action,
        );
        actions.insert(
          firstAction == -1 ? actions.length : firstAction,
          action,
        );
        _multiattackAction = action;
        _generatedMultiattackAction = action;
        _generatedMultiattackDescription = description;
        _multiattackDescriptionController.text = description;
      } else {
        _draft.actions!.remove(_multiattackAction);
        _multiattackAction = null;
        _generatedMultiattackAction = null;
        _generatedMultiattackDescription = null;
      }
    });
  }

  void _addTrait() {
    setState(() => _draft.traits!.add(CreatureTraitDraft()));
  }

  void _addAction() {
    setState(() => _draft.actions!.add(CreatureActionDraft()));
  }

  void _removeAction(CreatureActionDraft action) {
    setState(() {
      _draft.actions!.remove(action);
      if (identical(action, _multiattackAction)) {
        _multiattackAction = null;
        _generatedMultiattackAction = null;
        _generatedMultiattackDescription = null;
      }
    });
  }

  void _submit() {
    final form = _formKey.currentState!;
    if (!form.validate()) return;
    form.save();

    // final creature = Creature();
    _draft.savingThrows.isDexProf = isDexChecked;
    _draft.savingThrows.isStrProf = isStrChecked;
    _draft.savingThrows.isConProf = isConChecked;
    _draft.savingThrows.isIntProf = isIntChecked;
    _draft.savingThrows.isWisProf = isWisChecked;
    _draft.savingThrows.isChaProf = isChaChecked;

    _draft.skills?.isAcrobaticsProf = isAcrobatics;
    _draft.skills?.isAnimalHandlingProf = isAnimalHandling;
    _draft.skills?.isArcanaProf = isArcana;
    _draft.skills?.isAthleticsProf = isAthletics;
    _draft.skills?.isDeceptionProf = isDeception;
    _draft.skills?.isHistoryProf = isHistory;
    _draft.skills?.isInsightProf = isInsight;
    _draft.skills?.isIntimidationProf = isIntimidation;
    _draft.skills?.isInvestigationProf = isInvestigation;
    _draft.skills?.isMedicineProf = isMedicine;
    _draft.skills?.isNatureProf = isNature;
    _draft.skills?.isPerceptionProf = isPerception;
    _draft.skills?.isPerformanceProf = isPerformance;
    _draft.skills?.isPersuasionProf = isPersuasion;
    _draft.skills?.isReligionProf = isReligion;
    _draft.skills?.isSleightOfHandProf = isSleightHand;
    _draft.skills?.isStealthProf = isStealth;
    _draft.skills?.isSurvivalProf = isSurvival;

    _draft.abilityScores.strengthModifier = abilityModifier(
      _draft.abilityScores.strength,
    );
    _draft.abilityScores.dexterityModifier = abilityModifier(
      _draft.abilityScores.dexterity,
    );
    _draft.abilityScores.constitutionModifier = abilityModifier(
      _draft.abilityScores.constitution,
    );
    _draft.abilityScores.intelligenceModifier = abilityModifier(
      _draft.abilityScores.intelligence,
    );
    _draft.abilityScores.wisdomModifier = abilityModifier(
      _draft.abilityScores.wisdom,
    );
    _draft.abilityScores.charismaModifier = abilityModifier(
      _draft.abilityScores.charisma,
    );

    final parsedChallengeRating = tryParseFraction(_draft.challengeRating.cr);
    _draft.proficiencyBonus = parsedChallengeRating == null
        ? 2
        : proficiencyBonusCalc(parsedChallengeRating).toDouble();

    _draft.savingThrows.strength = savingThrowBonus(
      abilityScore: _draft.abilityScores.strength,
      proficient: _draft.savingThrows.isStrProf,
      proficiencyBonus: 2,
    );

    widget.onSubmit?.call(_draft.toCreature());
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.creature;

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Form(
        key: _formKey,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardSelected,
            borderRadius: BorderRadius.circular(AppSpacing.cornerRadiusMedium),
          ),
          padding: EdgeInsets.all(AppSpacing.spacingSmall),
          child: FocusTraversalGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: ElevatedButton(
                    onPressed: _submit,
                    child: Text(widget.isEditing ? 'Save' : 'Create'),
                  ),
                ),
                const SizedBox(height: AppSpacing.spacingSmall),
                HorizontalDivider(),
                const SizedBox(height: AppSpacing.spacingSmall),
                // StatblockSection(
                //   child: ElevatedButton(onPressed: _submit, child: Text('Save')),
                // ),
                StatblockSection(
                  child: TextFormField(
                    controller: _nameController,
                    style: Theme.of(context).textTheme.titleLarge,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: "Name",
                      labelStyle: Theme.of(context).textTheme.titleMedium,
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                        ? 'Name is required'
                        : null,
                    onSaved: (value) => _draft.name = value!,
                  ),
                ),
                StatblockSection(
                  child: Row(
                    children: [
                      Expanded(
                        child: StatblockEditSmallText(
                          maxLines: ResponsiveLayout.isMobilePlatform
                              ? 2
                              : null,
                          labelText: "Size",
                          startingValue: c?.size,
                          onSaved: (value) => _draft.size = value,
                        ),
                      ),
                      Expanded(
                        child: StatblockEditSmallText(
                          maxLines: ResponsiveLayout.isMobilePlatform
                              ? 2
                              : null,
                          labelText: "Type",
                          startingValue: c?.type,
                          onSaved: (value) => _draft.type = value,
                        ),
                      ),
                      Expanded(
                        child: StatblockEditSmallText(
                          maxLines: ResponsiveLayout.isMobilePlatform
                              ? 2
                              : null,
                          labelText: "Alignment",
                          startingValue: c?.alignment,
                          onSaved: (value) => _draft.alignment = value,
                        ),
                      ),
                    ],
                  ),
                ),
                StatblockSection(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: StatblockEditSmallText(
                              maxLines: ResponsiveLayout.isMobilePlatform
                                  ? 2
                                  : null,
                              labelText: "Armor Class",
                              startingValue: c?.armorClass.ac.toString(),
                              required: true,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.armorClass.ac = int.tryParse(value),
                            ),
                          ),
                          Expanded(
                            child: StatblockEditSmallText(
                              maxLines: ResponsiveLayout.isMobilePlatform
                                  ? 2
                                  : null,
                              labelText: "Armor Type",
                              startingValue: c?.armorClass.type,
                              onSaved: (value) =>
                                  _draft.armorClass.type = value,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Hit Points",
                              startingValue: c?.hitPoints.toString(),
                              required: true,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.hitPoints = int.tryParse(value) ?? 0,
                            ),
                          ),
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Formula (eg: 8d6 + 5)",
                              startingValue: c?.hitPointFormula,
                              onSaved: (value) =>
                                  _draft.hitPointFormula = value,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Walk Speed (ft)",
                              startingValue: c?.speed.walk?.toString(),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.speed.walk = int.tryParse(value),
                            ),
                          ),
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Fly Speed (ft)",
                              startingValue: c?.speed.fly?.toString(),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.speed.fly = int.tryParse(value),
                            ),
                          ),
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Climb Speed (ft)",
                              startingValue: c?.speed.climb?.toString(),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.speed.climb = int.tryParse(value),
                            ),
                          ),
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Swim Speed (ft)",
                              startingValue: c?.speed.swim?.toString(),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.speed.swim = int.tryParse(value),
                            ),
                          ),
                          Expanded(
                            child: StatblockEditSmallText(
                              labelText: "Burrow Speed (ft)",
                              startingValue: c?.speed.burrow?.toString(),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onSaved: (value) =>
                                  _draft.speed.burrow = int.tryParse(value),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // ---------- RESPONSIVE SECTION (Wrap) ----------
                StatblockSection(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      const double gap = AppSpacing.spacingMedium;
                      final bool isNarrow = ResponsiveLayout.isNarrow(
                        constraints.maxWidth,
                        breakpoint: (columnWidth * 3) + (gap * 2),
                      );

                      // Width left over after three fixed columns and their gaps.
                      final double remaining =
                          constraints.maxWidth - (columnWidth * 3) - (gap * 2);

                      // If the senses block fits on the same line, let it fill
                      // the rest. Otherwise it wraps and gets a normal column
                      // width (never wider than the available space).
                      final double maxAvailable =
                          constraints.maxWidth < columnWidth
                          ? constraints.maxWidth
                          : columnWidth;
                      final double sensesWidth = remaining >= columnWidth * 2
                          ? remaining - 50
                          : maxAvailable;

                      return FocusTraversalGroup(
                        child: Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          crossAxisAlignment: WrapCrossAlignment.start,
                          children: [
                            // ----- Column 1: ability scores + saving throws -----
                            SizedBox(
                              height: isNarrow ? null : checkBoxTableHeight,
                              width: isNarrow ? null : columnWidth,
                              child: FocusTraversalGroup(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    StatblockLabelRow(
                                      dataOne: 'Score',
                                      dataTwo: 'Proficient',
                                      alignment: TextAlign.center,
                                      width: smallBoxWidth,
                                    ),
                                    Row(
                                      children: [
                                        StatblockEditSmallText(
                                          width: smallBoxWidth,
                                          labelText: "Str",
                                          startingValue: c
                                              ?.abilityScores
                                              .strength
                                              .toString(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onSaved: (value) =>
                                              _draft.abilityScores.strength =
                                                  int.tryParse(value) ?? 0,
                                        ),
                                        SizedBox(
                                          width: smallBoxWidth,
                                          child: StatblockCheckbox(
                                            initialValue:
                                                c?.savingThrows.isStrProf ??
                                                isStrChecked,
                                            onChanged: (value) {
                                              setState(() {
                                                isStrChecked = value;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        StatblockEditSmallText(
                                          width: smallBoxWidth,
                                          labelText: "Dex",
                                          startingValue: c
                                              ?.abilityScores
                                              .dexterity
                                              .toString(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onSaved: (value) =>
                                              _draft.abilityScores.dexterity =
                                                  int.tryParse(value) ?? 0,
                                        ),
                                        SizedBox(
                                          width: smallBoxWidth,
                                          child: StatblockCheckbox(
                                            initialValue:
                                                c?.savingThrows.isDexProf ??
                                                isDexChecked,
                                            onChanged: (value) {
                                              setState(() {
                                                isDexChecked = value;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        StatblockEditSmallText(
                                          width: smallBoxWidth,
                                          labelText: "Con",
                                          startingValue: c
                                              ?.abilityScores
                                              .constitution
                                              .toString(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onSaved: (value) =>
                                              _draft
                                                      .abilityScores
                                                      .constitution =
                                                  int.tryParse(value) ?? 0,
                                        ),
                                        SizedBox(
                                          width: smallBoxWidth,
                                          child: StatblockCheckbox(
                                            initialValue:
                                                c?.savingThrows.isConProf ??
                                                isConChecked,
                                            onChanged: (value) {
                                              setState(() {
                                                isConChecked = value;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        StatblockEditSmallText(
                                          width: smallBoxWidth,
                                          labelText: "Int",
                                          startingValue: c
                                              ?.abilityScores
                                              .intelligence
                                              .toString(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onSaved: (value) =>
                                              _draft
                                                      .abilityScores
                                                      .intelligence =
                                                  int.tryParse(value) ?? 0,
                                        ),
                                        SizedBox(
                                          width: smallBoxWidth,
                                          child: StatblockCheckbox(
                                            initialValue:
                                                c?.savingThrows.isIntProf ??
                                                isIntChecked,
                                            onChanged: (value) {
                                              setState(() {
                                                isIntChecked = value;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        StatblockEditSmallText(
                                          width: smallBoxWidth,
                                          labelText: "Wis",
                                          startingValue: c?.abilityScores.wisdom
                                              .toString(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onSaved: (value) =>
                                              _draft.abilityScores.wisdom =
                                                  int.tryParse(value) ?? 0,
                                        ),
                                        SizedBox(
                                          width: smallBoxWidth,
                                          child: StatblockCheckbox(
                                            initialValue:
                                                c?.savingThrows.isWisProf ??
                                                isWisChecked,
                                            onChanged: (value) {
                                              setState(() {
                                                isWisChecked = value;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        StatblockEditSmallText(
                                          width: smallBoxWidth,
                                          labelText: "Cha",
                                          startingValue: c
                                              ?.abilityScores
                                              .charisma
                                              .toString(),
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onSaved: (value) =>
                                              _draft.abilityScores.charisma =
                                                  int.tryParse(value) ?? 0,
                                        ),
                                        SizedBox(
                                          width: smallBoxWidth,
                                          child: StatblockCheckbox(
                                            initialValue:
                                                c?.savingThrows.isChaProf ??
                                                isChaChecked,
                                            onChanged: (value) {
                                              setState(() {
                                                isChaChecked = value;
                                              });
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isNarrow) HorizontalDivider(),
                                  ],
                                ),
                              ),
                            ),
                            if (!isNarrow || remaining >= columnWidth)
                              StatblockVerticalDivider(
                                height: checkBoxTableHeight,
                              ),
                            // ----- Column 2: skills (first half) -----
                            SizedBox(
                              height: isNarrow ? null : checkBoxTableHeight,
                              width: isNarrow ? null : columnWidth,
                              child: FocusTraversalGroup(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    StatblockLabelRow(
                                      dataOne: 'Skill',
                                      dataTwo: 'Proficient',
                                      alignment: TextAlign.center,
                                      width: smallBoxWidth,
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Acrobatics',
                                      initalValue:
                                          c?.skills?.isAcrobaticsProf ??
                                          isAcrobatics,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isAcrobatics = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Animal Handling',
                                      initalValue:
                                          c?.skills?.isAnimalHandlingProf ??
                                          isAnimalHandling,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isAnimalHandling = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Arcana',
                                      initalValue:
                                          c?.skills?.isArcanaProf ?? isArcana,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isArcana = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Athletics',
                                      initalValue:
                                          c?.skills?.isAthleticsProf ??
                                          isAthletics,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isAthletics = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Deception',
                                      initalValue:
                                          c?.skills?.isDeceptionProf ??
                                          isDeception,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isDeception = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'History',
                                      initalValue:
                                          c?.skills?.isHistoryProf ?? isHistory,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isHistory = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Insight',
                                      initalValue:
                                          c?.skills?.isInsightProf ?? isInsight,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isInsight = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Intimidation',
                                      initalValue:
                                          c?.skills?.isIntimidationProf ??
                                          isIntimidation,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isIntimidation = value;
                                      }),
                                    ),
                                    StatblockCheckboxRow(
                                      label: 'Investigation',
                                      initalValue:
                                          c?.skills?.isInvestigationProf ??
                                          isInvestigation,
                                      width: smallBoxWidth,
                                      onChanged: (value) => setState(() {
                                        isInvestigation = value;
                                      }),
                                    ),
                                    if (isNarrow) ...[
                                      StatblockCheckboxRow(
                                        label: 'Medicine',
                                        initalValue:
                                            c?.skills?.isMedicineProf ??
                                            isMedicine,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isMedicine = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Nature',
                                        initalValue:
                                            c?.skills?.isNatureProf ?? isNature,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isNature = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Perception',
                                        initalValue:
                                            c?.skills?.isPerceptionProf ??
                                            isPerception,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isPerception = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Performance',
                                        initalValue:
                                            c?.skills?.isPerformanceProf ??
                                            isPerformance,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isPerformance = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Persuasion',
                                        initalValue:
                                            c?.skills?.isPersuasionProf ??
                                            isPersuasion,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isPersuasion = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Religion',
                                        initalValue:
                                            c?.skills?.isReligionProf ??
                                            isReligion,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isReligion = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Sleight of Hand',
                                        initalValue:
                                            c?.skills?.isSleightOfHandProf ??
                                            isSleightHand,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isSleightHand = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Stealth',
                                        initalValue:
                                            c?.skills?.isStealthProf ??
                                            isStealth,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isStealth = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Survival',
                                        initalValue:
                                            c?.skills?.isSurvivalProf ??
                                            isSurvival,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isSurvival = value;
                                        }),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            if (!isNarrow || remaining >= columnWidth)
                              StatblockVerticalDivider(
                                height: checkBoxTableHeight,
                              ),
                            // ----- Column 3: skills (second half) -----
                            if (!isNarrow)
                              SizedBox(
                                height: checkBoxTableHeight,
                                width: columnWidth,
                                child: FocusTraversalGroup(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      if (!isNarrow)
                                        StatblockLabelRow(
                                          dataOne: 'Skill',
                                          dataTwo: 'Proficient',
                                          alignment: TextAlign.center,
                                          width: smallBoxWidth,
                                        ),
                                      StatblockCheckboxRow(
                                        label: 'Medicine',
                                        initalValue:
                                            c?.skills?.isMedicineProf ??
                                            isMedicine,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isMedicine = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Nature',
                                        initalValue:
                                            c?.skills?.isNatureProf ?? isNature,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isNature = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Perception',
                                        initalValue:
                                            c?.skills?.isPerceptionProf ??
                                            isPerception,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isPerception = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Performance',
                                        initalValue:
                                            c?.skills?.isPerformanceProf ??
                                            isPerformance,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isPerformance = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Persuasion',
                                        initalValue:
                                            c?.skills?.isPersuasionProf ??
                                            isPersuasion,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isPersuasion = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Religion',
                                        initalValue:
                                            c?.skills?.isReligionProf ??
                                            isReligion,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isReligion = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Sleight of Hand',
                                        initalValue:
                                            c?.skills?.isSleightOfHandProf ??
                                            isSleightHand,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isSleightHand = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Stealth',
                                        initalValue:
                                            c?.skills?.isStealthProf ??
                                            isStealth,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isStealth = value;
                                        }),
                                      ),
                                      StatblockCheckboxRow(
                                        label: 'Survival',
                                        initalValue:
                                            c?.skills?.isSurvivalProf ??
                                            isSurvival,
                                        width: smallBoxWidth,
                                        onChanged: (value) => setState(() {
                                          isSurvival = value;
                                        }),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            if (!isNarrow)
                              StatblockVerticalDivider(
                                height: checkBoxTableHeight,
                              ),
                            HorizontalDivider(),
                            // ----- Block 4: Damage vulnerability / resist / immune / condition immune -----
                            SizedBox(
                              height: checkBoxTableHeight,
                              width: isNarrow ? null : double.infinity,
                              // width: isNarrow ? null : sensesWidth > remaining ? double.infinity : sensesWidth,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: StatblockEditSmallText(
                                      labelText: 'Damage Vulnerabilities',
                                      startingValue: c?.damageVulnerable,
                                      onSaved: (value) =>
                                          _draft.damageVulnerable = value,
                                      maxLines: isNarrow ? 4 : 6,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: StatblockEditSmallText(
                                      labelText: 'Damage Resistances',
                                      startingValue: c?.damageResist,
                                      onSaved: (value) =>
                                          _draft.damageResist = value,
                                      maxLines: isNarrow ? 4 : 6,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: StatblockEditSmallText(
                                      labelText: 'Damage Immunities',
                                      startingValue: c?.damageImmune,
                                      onSaved: (value) =>
                                          _draft.damageImmune = value,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: StatblockEditSmallText(
                                      labelText: 'Condition Immunities',
                                      startingValue: c?.conditionImmune,
                                      onSaved: (value) =>
                                          _draft.conditionImmune = value,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // if (remaining >= columnWidth)
                            //   StatblockVerticalDivider(height: checkBoxTableHeight),
                            HorizontalDivider(),
                            // ----- Block 5: senses / languages / CR -----
                            SizedBox(
                              height: checkBoxTableHeight,
                              width: isNarrow ? null : double.infinity,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: StatblockEditSmallText(
                                      labelText: 'Senses',
                                      startingValue: c?.senses.toString(),
                                      onSaved: (value) => _draft.senses = value,
                                      maxLines: isNarrow ? 4 : 6,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 4,
                                    child: StatblockEditSmallText(
                                      labelText: 'Languages',
                                      startingValue: c?.languages.toString(),
                                      onSaved: (value) =>
                                          _draft.languages = value,
                                      maxLines: isNarrow ? 4 : 6,
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: StatblockEditSmallText(
                                      labelText: 'Challenge Rating',
                                      startingValue: c?.challengeRating.cr
                                          .toString(),
                                      keyboardType: TextInputType.text,
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9/]'),
                                        ),
                                      ],
                                      onSaved: (value) =>
                                          _draft.challengeRating.cr = value,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                // ---------- END RESPONSIVE SECTION ----------
                StatblockSection(
                  child: SpellCastingTile(
                    creatureDraft: _draft,
                    creature: c,
                    onSaved: (value) => _draft.spellCasting!.name = value,
                  ),
                ),
                StatblockSection(
                  child: InnateSpellCastingTile(creatureDraft: _draft),
                ),
                StatblockSection(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Padding(
                            padding: EdgeInsetsGeometry.symmetric(
                              horizontal: AppSpacing.spacingSmall,
                              vertical: AppSpacing.spacingSmall,
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size(buttonWidth, buttonHeight),
                              ),
                              onPressed: _addTrait,
                              child: Text(
                                '+',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ),
                          ),
                          SizedBox(
                            height: 50,
                            child: Center(
                              child: Text(
                                'Traits',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ),
                        ],
                      ),
                      ..._draft.traits!.map((trait) {
                        return Column(
                          key: ObjectKey(trait),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: StatblockEditSmallText(
                                    labelText: 'Name',
                                    startingValue: trait.name,
                                    onSaved: (value) => trait.name = value,
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsetsGeometry.symmetric(
                                    horizontal: AppSpacing.spacingSmall,
                                    vertical: AppSpacing.spacingSmall,
                                  ),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: Size(
                                        buttonWidth,
                                        buttonHeight,
                                      ),
                                    ),
                                    onPressed: () => setState(
                                      () => _draft.traits!.remove(trait),
                                    ),
                                    child: Text(
                                      '-',
                                      semanticsLabel: 'Remove trait',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            StatblockEditSmallText(
                              labelText: 'Description',
                              startingValue: trait.description,
                              onSaved: (value) => trait.description = value,
                              maxLines: 4,
                            ),
                            const SizedBox(height: AppSpacing.spacingMedium),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
                StatblockSection(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Padding(
                            padding: EdgeInsetsGeometry.symmetric(
                              horizontal: AppSpacing.spacingSmall,
                              vertical: AppSpacing.spacingSmall,
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size(buttonWidth, buttonHeight),
                              ),
                              onPressed: _addAction,
                              child: Text(
                                '+',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              SizedBox(
                                height: 50,
                                child: Center(
                                  child: Text(
                                    'Actions',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ),
                              ),
                              SizedBox(width: 50),
                              SizedBox(
                                width: 50,
                                child: StatblockCheckbox(
                                  key: ValueKey(_multiattackAction != null),
                                  initialValue: _multiattackAction != null,
                                  onChanged: _setMultiattack,
                                ),
                              ),
                              SizedBox(
                                width: 125,
                                child: Text(
                                  'Multiattack',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      ..._draft.actions!.map((action) {
                        return Column(
                          key: ObjectKey(action),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: StatblockEditSmallText(
                                    labelText: 'Name',
                                    startingValue: action.name,
                                    onSaved: (value) => action.name = value,
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsetsGeometry.symmetric(
                                    horizontal: AppSpacing.spacingSmall,
                                    vertical: AppSpacing.spacingSmall,
                                  ),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: Size(
                                        buttonWidth,
                                        buttonHeight,
                                      ),
                                    ),
                                    onPressed: () => _removeAction(action),
                                    child: Text(
                                      '-',
                                      semanticsLabel: 'Remove action',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            DropdownMenu<ActionType>(
                              initialSelection:
                                  action.type ?? ActionType.action,
                              onSelected: (ActionType? value) {
                                if (value == null) return;
                                setState(() => action.type = value);
                              },
                              textStyle: Theme.of(context).textTheme.titleSmall,
                              dropdownMenuEntries: ActionType.values
                                  .map(
                                    (choice) => DropdownMenuEntry<ActionType>(
                                      value: choice,
                                      label: choice.label,
                                    ),
                                  )
                                  .toList(),
                            ),
                            StatblockEditSmallText(
                              labelText: 'Description',
                              startingValue: action.description,
                              controller:
                                  identical(action, _generatedMultiattackAction)
                                  ? _multiattackDescriptionController
                                  : null,
                              onSaved: (value) => action.description = value,
                              maxLines: 4,
                            ),
                            const SizedBox(height: AppSpacing.spacingMedium),
                            HorizontalDivider(),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ****************
/// Statblock Classes
/// ***************

/// ****************
/// Statblock Components
/// ***************

/// Compact text styling shared by fields in the stat-block editor.
class StatblockEditSmallText extends StatelessWidget {
  const StatblockEditSmallText({
    super.key,
    required this.labelText,
    required this.onSaved,
    required this.startingValue,
    this.required = false,
    this.keyboardType,
    this.inputFormatters,
    this.width,
    this.maxLines,
    this.controller,
  });

  final String labelText;
  final void Function(String) onSaved;
  final String? startingValue;
  final bool required;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final double? width;
  final int? maxLines;
  final TextEditingController? controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.only(
          bottom: AppSpacing.spacingSmall,
          top: AppSpacing.spacingSmall,
        ),
        child: TextFormField(
          maxLines: maxLines,
          initialValue: controller == null ? startingValue : null,
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: Theme.of(context).textTheme.labelSmall,
          decoration: InputDecoration(
            border: OutlineInputBorder(),
            labelText: labelText,
            labelStyle: Theme.of(context).textTheme.titleSmall,
          ),
          validator: (value) =>
              required && (value == null || value.trim().isEmpty)
              ? '$labelText is required'
              : null,
          onSaved: (v) => onSaved((v ?? '').trim()),
        ),
      ),
    );
  }
}

/// Checkbox with the editor's shared visual treatment and label.
class StatblockCheckbox extends StatefulWidget {
  const StatblockCheckbox({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  final bool initialValue;
  final ValueChanged<bool> onChanged;

  @override
  State<StatblockCheckbox> createState() => _StatblockCheckboxState();
}

class _StatblockCheckboxState extends State<StatblockCheckbox> {
  late bool _checked;

  @override
  void initState() {
    super.initState();
    _checked = widget.initialValue;
  }

  bool get checked => _checked;

  @override
  Widget build(BuildContext context) {
    return Checkbox(
      activeColor: AppColors.primary,
      checkColor: Colors.white,
      value: _checked,
      onChanged: (bool? value) {
        if (value == null) return;
        setState(() {
          _checked = value;
        });
        widget.onChanged(_checked);
      },
    );
  }
}

/// Lays out a stat-block field label beside its corresponding value/editor.
class StatblockLabelRow extends StatelessWidget {
  const StatblockLabelRow({
    super.key,
    required this.dataOne,
    required this.dataTwo,
    this.alignment,
    this.width,
  });

  final String dataOne;
  final String dataTwo;
  final TextAlign? alignment;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: width,
              child: Text(
                dataOne,
                textAlign: alignment,
                style: Theme.of(context).textTheme.headlineSmall,
              ), // StatblockSmallText(data: dataOne, alignment: alignment),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: width,
              child: Text(
                dataTwo,
                textAlign: alignment,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Arranges related proficiency checkboxes into a consistent row.
class StatblockCheckboxRow extends StatelessWidget {
  const StatblockCheckboxRow({
    super.key,
    required this.label,
    required this.initalValue,
    required this.onChanged,
    this.width = 100,
  });

  final String label;
  final bool initalValue;
  final ValueChanged<bool> onChanged;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: width,
          child: StatblockSmallText(data: label, alignment: TextAlign.center),
        ),
        SizedBox(
          width: width,
          child: StatblockCheckbox(
            initialValue: initalValue,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

/// Expands and edits one spellcasting block in the creature editor.
class SpellCastingTile extends StatefulWidget {
  const SpellCastingTile({
    super.key,
    required this.onSaved,
    required this.creatureDraft,
    this.creature,
  });
  final ValueChanged<String> onSaved;
  final Creature? creature;
  final CreatureDraft creatureDraft;

  @override
  State<SpellCastingTile> createState() => _SpellCastingTileState();
}

class _SpellCastingTileState extends State<SpellCastingTile> {
  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        maintainState: true,
        title: Text(
          'Spellcasting',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        children: <Widget>[
          for (var level = 0; level <= 9; level++)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        start: AppSpacing.spacingSmall,
                      ),
                      child: SizedBox(
                        width: 95,
                        child: StatblockSmallText(
                          data: spellLevelNames[level]!,
                          alignment: TextAlign.start,
                        ),
                      ),
                    ),
                    Expanded(
                      child: StatblockEditSmallText(
                        labelText: 'Spell Names (comma-separated)',
                        onSaved: (value) {
                          widget
                              .creatureDraft
                              .spellCasting!
                              .spells![level]!
                              .spells = _splitSpellNames(
                            value,
                          );
                        },
                        startingValue: widget
                            .creatureDraft
                            .spellCasting!
                            .spells![level]!
                            .spells
                            ?.join(', '),
                      ),
                    ),
                  ],
                ),
                if (level > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 95),
                    child: StatblockEditSmallText(
                      labelText: 'Number of Spell Slots',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onSaved: (value) {
                        widget
                            .creatureDraft
                            .spellCasting!
                            .spells![level]!
                            .slots = int.tryParse(
                          value,
                        );
                      },
                      startingValue: widget
                          .creatureDraft
                          .spellCasting!
                          .spells![level]!
                          .slots
                          ?.toString(),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

List<String> _splitSpellNames(String value) {
  final names = <String>[];
  // Imported spell conditions can contain commas inside parentheses.
  var depth = 0;
  var start = 0;
  for (var index = 0; index < value.length; index++) {
    final character = value[index];
    if (character == '(') {
      depth++;
    } else if (character == ')' && depth > 0) {
      depth--;
    } else if (character == ',' && depth == 0) {
      final name = value.substring(start, index).trim();
      if (name.isNotEmpty) names.add(name);
      start = index + 1;
    }
  }
  final name = value.substring(start).trim();
  if (name.isNotEmpty) names.add(name);
  return names;
}

/// Edits spell lists grouped by innate casting frequency.
class InnateSpellCastingTile extends StatefulWidget {
  const InnateSpellCastingTile({super.key, required this.creatureDraft});

  final CreatureDraft creatureDraft;

  @override
  State<InnateSpellCastingTile> createState() => _InnateSpellCastingTileState();
}

class _InnateSpellCastingTileState extends State<InnateSpellCastingTile> {
  late final Map<String, List<String>> _spells;

  @override
  void initState() {
    super.initState();
    final casting = widget.creatureDraft.spellCasting!;
    _spells = casting.innateSpell ??= {};
    _spells.putIfAbsent('will', () => []);
  }

  @override
  Widget build(BuildContext context) {
    final available = [
      for (var count = 1; count <= 9; count++) ...['$count', '${count}e'],
    ].where((key) => !_spells.containsKey(key)).toList();
    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        maintainState: true,
        title: Text(
          'Innate Spellcasting',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        children: [
          for (final entry in _spells.entries)
            Padding(
              key: ValueKey('innate-${entry.key}'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spacingSmall,
              ),
              child: StatblockEditSmallText(
                labelText:
                    '${innateSpellFrequencyName(entry.key)} (comma-separated)',
                startingValue: entry.value.join(', '),
                onSaved: (value) {
                  _spells[entry.key] = _splitSpellNames(value);
                },
              ),
            ),
          if (available.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spacingSmall,
              ),
              child: InputDecorator(
                decoration: const InputDecoration(border: OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    hint: Text(
                      'Add daily spell frequency',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    items: [
                      for (final key in available)
                        DropdownMenuItem(
                          value: key,
                          child: Text(
                            innateSpellFrequencyName(key),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                    onChanged: (key) {
                      if (key != null) {
                        setState(() => _spells[key] = []);
                      }
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
