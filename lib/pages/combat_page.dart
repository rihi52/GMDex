// Encounter assembly screen for selecting participants and setting initiative.
//
// It loads available players and creatures, validates encounter fields, and
// routes the assembled domain model to either persistence or live combat.
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:gmdex/theme/apptheme.dart';
import 'package:gmdex/components/creature_card.dart';
import 'package:gmdex/components/multi_select_filter.dart';
import 'package:gmdex/components/player_card.dart';
import 'package:gmdex/components/responsive_layout.dart';
import 'package:gmdex/models/combat.dart';
import 'package:gmdex/components/combatant_card.dart';
import 'package:gmdex/components/confirm_exit_without_saving.dart';
import 'package:gmdex/database/database.dart';
import 'package:gmdex/database/encounter_writer.dart';
import 'package:gmdex/database/database_initialize.dart';
import 'package:gmdex/pages/combat_run_page.dart';
import 'package:gmdex/components/difficulty_calculator.dart';
import 'package:gmdex/components/notes_drawer.dart';
import 'package:gmdex/components/creature_calculations.dart'
    show abilityModifier;
import 'package:gmdex/models/creature.dart' show crToXp;
import 'package:gmdex/components/dice_roller.dart';
import 'package:gmdex/session_state.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Starts a new encounter or edits/copies the supplied saved encounter.
class EncounterBuildPage extends StatefulWidget {
  const EncounterBuildPage({
    super.key,
    this.encounter,
    this.isCopy = false,
    this.editingRunningEncounter = false,
  });

  final Encounter? encounter;
  final bool isCopy;
  final bool editingRunningEncounter;

  @override
  State<EncounterBuildPage> createState() => _EncounterBuildPageState();
}

class _EncounterBuildPageState extends State<EncounterBuildPage> {
  final _formKey = GlobalKey<FormState>();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _playerSearchController = SearchController();
  final _creatureSearchController = SearchController();
  late final TextEditingController _encounterNameController;
  late final TextEditingController _encounterNotesController;
  late List<Object?> _initialState;
  bool _confirmingReturn = false;

  List<PlayerRow> _allPlayers = [];
  List<CreatureRow> _allCreatures = [];
  bool _catalogsLoaded = false;
  int _initiativeRollVersion = 0;
  int? _selectedId; // creature id, so the highlight survives filtering
  String? playerSearchTerm;
  String? creatureSearchTerm;
  Set<String> _typeFilter = {};
  String _sizeFilter = '';
  String _sourceFilter = '';
  String _crMin = '';
  String _crMax = '';
  late Encounter currentEncounter;
  Future<void>? _defaultNameLoad;

  double searchBarWidth = 260;
  double buttonWidth = 75;
  double buttonHeight = 40;
  double drawerWidth = 380;

  @override
  void dispose() {
    _playerSearchController.dispose();
    _creatureSearchController.dispose();
    _encounterNameController.dispose();
    _encounterNotesController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Copying deliberately drops the database id so save creates a new record.
    final initialEncounter = widget.encounter;
    currentEncounter = initialEncounter == null
        ? Encounter(name: 'Encounter 1', currentTurnIndex: 0, combatants: [])
        : Encounter(
            id: widget.isCopy ? null : initialEncounter.id,
            name: widget.isCopy
                ? '${initialEncounter.name} (Copy)'
                : initialEncounter.name,
            currentTurnIndex: initialEncounter.currentTurnIndex,
            combatants: initialEncounter.combatants
                .map((combatant) => combatant.copy())
                .toList(),
            encounterNotes: initialEncounter.encounterNotes,
            hasStarted: widget.isCopy ? false : initialEncounter.hasStarted,
          );
    _encounterNameController = TextEditingController(
      text: currentEncounter.name,
    );
    _encounterNotesController = TextEditingController(
      text: currentEncounter.encounterNotes ?? '',
    );
    _initialState = _encounterState();
    if (initialEncounter == null) {
      _defaultNameLoad = _loadDefaultName();
    }
    _loadData();
  }

  List<Object?> _encounterState() => Encounter(
    name: _encounterNameController.text,
    currentTurnIndex: currentEncounter.currentTurnIndex,
    combatants: currentEncounter.combatants,
    encounterNotes: _encounterNotesController.text,
    hasStarted: currentEncounter.hasStarted,
  ).stateSnapshot;

  Future<void> _returnFromEditor() async {
    if (_confirmingReturn || !Navigator.of(context).canPop()) return;
    if (!listEquals(_initialState, _encounterState())) {
      _confirmingReturn = true;
      final confirmed = await confirmExitWithoutSaving(context);
      _confirmingReturn = false;
      if (!confirmed || !mounted) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _loadDefaultName() async {
    final name = database.encounters.name;
    final query = database.selectOnly(database.encounters)..addColumns([name]);
    final existingNames = (await query.get())
        .map((row) => row.read(name))
        .toSet();
    if (!mounted) return;
    var number = 1;
    while (existingNames.contains('Encounter $number')) {
      number++;
    }
    currentEncounter = Encounter(
      name: 'Encounter $number',
      currentTurnIndex: 0,
      combatants: [],
    );
    _encounterNameController.text = currentEncounter.name;
    _initialState = _encounterState();
  }

  Future<void> _loadData() async {
    // Keep both participant catalogs available for the builder's search lists.
    final playerRows = await (database.select(
      database.players,
    )..orderBy([(p) => OrderingTerm.asc(p.pName)])).get();
    final creatureRows = await (database.select(
      database.creatures,
    )..orderBy([(c) => OrderingTerm.asc(c.name)])).get();
    if (!mounted) return;
    setState(() {
      _allPlayers = playerRows;
      _allCreatures = creatureRows;
      _catalogsLoaded = true;
      _resetStaleCreatureFilters();
    });
  }

  int get _activeCreatureFilterCount =>
      [_sizeFilter, _sourceFilter].where((filter) => filter.isNotEmpty).length +
      (_typeFilter.isNotEmpty ? 1 : 0) +
      (_crMin.isNotEmpty || _crMax.isNotEmpty ? 1 : 0);

  String _baseType(String? raw) =>
      (raw ?? '').split('(').first.trim().toLowerCase();

  String _capitalize(String value) =>
      value.isEmpty ? value : value[0].toUpperCase() + value.substring(1);

  double? _crValue(String? cr) {
    if (cr == null || cr.isEmpty) return null;
    if (cr.contains('/')) {
      final parts = cr.split('/');
      if (parts.length != 2) return null;
      final numerator = double.tryParse(parts[0]);
      final denominator = double.tryParse(parts[1]);
      if (numerator == null || denominator == null || denominator == 0) {
        return null;
      }
      return numerator / denominator;
    }
    return double.tryParse(cr);
  }

  List<String> get _creatureTypes {
    final types = <String>{};
    for (final creature in _allCreatures) {
      final type = _baseType(creature.type);
      if (type.isNotEmpty) types.add(type);
    }
    return types.toList()..sort();
  }

  List<String> get _creatureSizes {
    const order = ['tiny', 'small', 'medium', 'large', 'huge', 'gargantuan'];
    final sizes = _allCreatures
        .map((creature) => (creature.size ?? '').toLowerCase())
        .toSet();
    return order.where(sizes.contains).toList();
  }

  List<String> get _creatureSources =>
      _allCreatures
          .map((creature) => creature.source)
          .whereType<String>()
          .where((source) => source.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  List<String> get _challengeRatings => crToXp.keys.toList();

  void _resetStaleCreatureFilters() {
    _typeFilter.retainAll(_creatureTypes);
    if (_sizeFilter.isNotEmpty && !_creatureSizes.contains(_sizeFilter)) {
      _sizeFilter = '';
    }
    if (_sourceFilter.isNotEmpty && !_creatureSources.contains(_sourceFilter)) {
      _sourceFilter = '';
    }
  }

  void _openNavigationDrawer(double availableWidth) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (drawerContext, _, _) => Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: ResponsiveLayout.drawerWidth(
            availableWidth,
            desktopWidth: MediaQuery.sizeOf(
              drawerContext,
            ).width.clamp(0.0, 300.0).toDouble(),
          ),
          child: Drawer(
            child: SafeArea(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ListTile(
                    leading: const Icon(Icons.arrow_back),
                    title: const Text('Return'),
                    onTap: () {
                      Navigator.of(drawerContext).pop();
                      if (mounted) _returnFromEditor();
                    },
                  ),
                  ListTile(
                    leading: const Icon(Symbols.settings),
                    title: const Text('Settings'),
                    onTap: () {
                      Navigator.of(drawerContext).pop();
                      if (mounted) {
                        Navigator.of(context).pushNamed('/settings');
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (_, animation, _, child) => SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(-1, 0),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  Widget _navigationMenuButton(double availableWidth) {
    return IconButton(
      tooltip: 'Open menu',
      icon: const Icon(Icons.menu),
      onPressed: () => _openNavigationDrawer(availableWidth),
    );
  }

  Future<void> _showCreatureFilterDialog() async {
    var type = Set<String>.of(_typeFilter);
    var size = _sizeFilter;
    var source = _sourceFilter;
    var crMin = _crMin;
    var crMax = _crMax;

    final applied = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Creature Filters'),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MultiSelectFilter(
                    label: 'Type',
                    selected: type,
                    options: _creatureTypes,
                    onChanged: (value) => setLocal(() => type = value),
                    labelFor: _capitalize,
                  ),
                  _creatureFilterDropdown(
                    'Size',
                    size,
                    _creatureSizes,
                    (value) => setLocal(() => size = value),
                    labelFor: _capitalize,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _creatureFilterDropdown(
                          'Min CR',
                          crMin,
                          _challengeRatings,
                          (value) => setLocal(() => crMin = value),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _creatureFilterDropdown(
                          'Max CR',
                          crMax,
                          _challengeRatings,
                          (value) => setLocal(() => crMax = value),
                        ),
                      ),
                    ],
                  ),
                  _creatureFilterDropdown(
                    'Source',
                    source,
                    _creatureSources,
                    (value) => setLocal(() => source = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () => setLocal(() {
                type = {};
                size = '';
                source = '';
                crMin = '';
                crMax = '';
              }),
              child: Text(
                'Clear',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                'Cancel',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'Apply',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ),
    );

    if (applied != true || !mounted) return;
    final minValue = _crValue(crMin);
    final maxValue = _crValue(crMax);
    if (minValue != null && maxValue != null && minValue > maxValue) {
      final oldMin = crMin;
      crMin = crMax;
      crMax = oldMin;
    }
    setState(() {
      _typeFilter = type;
      _sizeFilter = size;
      _sourceFilter = source;
      _crMin = crMin;
      _crMax = crMax;
    });
  }

  Widget _creatureFilterDropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged, {
    String Function(String)? labelFor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label|$value'),
        initialValue: value,
        isExpanded: true,
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: [
          DropdownMenuItem(
            value: '',
            child: Text('All', style: Theme.of(context).textTheme.bodyMedium),
          ),
          for (final option in options)
            DropdownMenuItem(
              value: option,
              child: Text(
                labelFor == null ? option : labelFor(option),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
        ],
        onChanged: (value) => onChanged(value ?? ''),
      ),
    );
  }

  Widget _difficultyCalculator() {
    return SingleChildScrollView(
      child: EncounterDifficultyCalculator(
        combatants: currentEncounter.combatants,
        players: _allPlayers,
        creatures: _allCreatures,
      ),
    );
  }

  bool _saveForm() {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return false;
    if (currentEncounter.combatants.any(
      (combatant) => combatant.initiative == null,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid initiative for every combatant.'),
        ),
      );
      return false;
    }
    form.save();
    return true;
  }

  Future<void> _start() async {
    if (!_saveForm()) return;

    final encounterToRun = Encounter(
      id: currentEncounter.id,
      name: currentEncounter.name,
      currentTurnIndex: currentEncounter.currentTurnIndex,
      combatants: List.of(currentEncounter.combatants),
      encounterNotes: currentEncounter.encounterNotes,
      hasStarted: true,
    );

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            RunCombatPage(encounter: encounterToRun, isSession: isSession),
      ),
    );
  }

  void _saveEncounterName(String? value) {
    currentEncounter = Encounter(
      id: currentEncounter.id,
      name: value?.trim() ?? '',
      currentTurnIndex: currentEncounter.currentTurnIndex,
      combatants: currentEncounter.combatants,
      encounterNotes: currentEncounter.encounterNotes,
      hasStarted: currentEncounter.hasStarted,
    );
  }

  void _saveEncounterNotes(String? value) {
    currentEncounter = Encounter(
      id: currentEncounter.id,
      name: currentEncounter.name,
      currentTurnIndex: currentEncounter.currentTurnIndex,
      combatants: currentEncounter.combatants,
      encounterNotes: value ?? '',
      hasStarted: currentEncounter.hasStarted,
    );
  }

  Future<void> _save() async {
    if (!_saveForm()) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final savedId = await saveEncounter(
        database,
        currentEncounter,
        existingId: widget.isCopy ? null : currentEncounter.id,
      );
      currentEncounter = Encounter(
        id: savedId,
        name: currentEncounter.name,
        currentTurnIndex: currentEncounter.currentTurnIndex,
        combatants: currentEncounter.combatants,
        encounterNotes: currentEncounter.encounterNotes,
        hasStarted: currentEncounter.hasStarted,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Saved ${currentEncounter.name}.')),
      );
      Navigator.of(context).pop(savedId);
    } catch (error) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Could not save encounter: $error')),
        );
      }
      return;
    }
  }

  void _rollInitiative() {
    final creaturesById = {for (final row in _allCreatures) row.id: row};
    final combatants = currentEncounter.combatants.where(
      (combatant) => !combatant.isPlayer,
    );
    for (final combatant in combatants) {
      if (!creaturesById.containsKey(combatant.creatureId)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not roll initiative: creature "${combatant.name}" was not found.',
            ),
          ),
        );
        return;
      }
    }

    setState(() {
      for (final combatant in combatants) {
        final creature = creaturesById[combatant.creatureId]!;
        combatant.initiative = diceRoller(
          diceSize: 20,
          modifier: abilityModifier(creature.dexterity),
        );
      }
      _initiativeRollVersion++;
    });
  }

  // ---------- Shared pieces used by both layouts ----------

  List<CreatureRow> get _visibleCreatures {
    final term = creatureSearchTerm?.toLowerCase() ?? '';
    final minCr = _crValue(_crMin);
    final maxCr = _crValue(_crMax);

    return _allCreatures.where((creature) {
      final matchesName =
          term.isEmpty || creature.name.toLowerCase().contains(term);
      final matchesType =
          _typeFilter.isEmpty || _typeFilter.contains(_baseType(creature.type));
      final matchesSize =
          _sizeFilter.isEmpty ||
          (creature.size ?? '').toLowerCase() == _sizeFilter;
      final matchesSource =
          _sourceFilter.isEmpty || creature.source == _sourceFilter;

      var matchesCr = true;
      if (minCr != null || maxCr != null) {
        final cr = _crValue(creature.challengeRating);
        matchesCr =
            cr != null &&
            (minCr == null || cr >= minCr) &&
            (maxCr == null || cr <= maxCr);
      }

      return matchesName &&
          matchesType &&
          matchesSize &&
          matchesSource &&
          matchesCr;
    }).toList();
  }

  List<PlayerRow> get _visiblePlayers =>
      (playerSearchTerm == null || playerSearchTerm!.isEmpty)
      ? _allPlayers
      : _allPlayers
            .where(
              (player) => player.pName.toLowerCase().contains(
                playerSearchTerm!.toLowerCase(),
              ),
            )
            .toList();

  Widget _playerList(EdgeInsets padding) {
    final visiblePlayers = _visiblePlayers;
    return ListView.builder(
      padding: padding,
      itemCount: visiblePlayers.length,
      itemBuilder: (context, index) {
        final data = visiblePlayers[index];
        return SizedBox(
          height: 100,
          child: PlayerCard(
            name: data.pName,
            pClass: data.pClass,
            level: data.pLevel ?? 1,
            onTap: () {
              setState(() {
                if (!currentEncounter.combatants.any(
                  (combatant) => combatant.playerId == data.pId,
                )) {
                  currentEncounter.combatants.add(
                    Combatant(
                      name: data.pName,
                      isPlayer: true,
                      currentHitPoints: data.pHitPoints ?? 0,
                      maxHitPoints: data.pHitPoints ?? 0,
                      initiative: 0,
                      quantity: 1,
                      playerId: data.pId,
                    ),
                  );
                }
              });
            },
          ),
        );
      },
    );
  }

  Widget _creatureList(EdgeInsets padding) {
    final visibleCreatures = _visibleCreatures;
    return ListView.builder(
      padding: padding,
      itemCount: visibleCreatures.length,
      itemBuilder: (context, index) {
        final row = visibleCreatures[index];
        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 100),
          child: CreatureCard(
            name: row.name,
            type: row.type ?? '',
            size: row.size ?? '',
            cr: row.challengeRating ?? '0',
            source: row.source,
            selected: _selectedId == row.id,
            onTap: () {
              setState(() {
                _selectedId = row.id;
                currentEncounter.combatants.add(
                  Combatant(
                    name: row.name,
                    isPlayer: false,
                    currentHitPoints: row.hitPoints ?? 0,
                    maxHitPoints: row.hitPoints ?? 0,
                    initiative: 0,
                    quantity: 1,
                    creatureId: row.id,
                  ),
                );
              });
            },
          ),
        );
      },
    );
  }

  Widget _encounterList() {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacingMedium),
      itemCount: currentEncounter.combatants.length,
      itemBuilder: (context, index) {
        final combatant = currentEncounter.combatants[index];
        return BuildCombatantCard(
          key: ObjectKey(combatant),
          isCreature: !combatant.isPlayer,
          combatant: combatant,
          initiativeRollVersion: combatant.isPlayer
              ? 0
              : _initiativeRollVersion,
          onQuantityChanged: (_) => setState(() {}),
          onMaskedChanged: (_) => setState(() {}),
          onAllyChanged: (_) => setState(() {}),
          onDelete: () =>
              setState(() => currentEncounter.combatants.remove(combatant)),
        );
      },
    );
  }

  Widget _actionButton(String label, VoidCallback? onPressed) {
    return SizedBox(
      width: ResponsiveLayout.isMobilePlatform ? 55 : 65,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          minimumSize: ResponsiveLayout.isMobilePlatform
              ? Size(55, 35)
              : Size(buttonWidth, buttonHeight),
          textStyle: Theme.of(context).textTheme.bodyLarge,
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.spacingSmall),
        ),
        child: Text(label),
      ),
    );
  }

  Widget _searchBar(
    String hint,
    SearchController searchController,
    ValueChanged<String> onChanged,
    List<Widget> Function() suggestions,
    bool isCreatures,
  ) {
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: searchBarWidth, maxWidth: 450),
      child: SizedBox(
        width: double.infinity,
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: SearchAnchor(
                searchController: searchController,
                builder: (BuildContext context, SearchController controller) {
                  return SearchBar(
                    controller: controller,
                    hintText: hint,
                    onChanged: onChanged,
                    constraints: const BoxConstraints(
                      minWidth: 0,
                      minHeight: 40,
                      maxHeight: 40,
                    ),
                  );
                },
                suggestionsBuilder:
                    (BuildContext context, SearchController controller) {
                      return suggestions();
                    },
              ),
            ),
            SizedBox(width: AppSpacing.spacingMedium),
            if (isCreatures)
              SizedBox(
                width: 30,
                height: 40,
                child: IconButton(
                  onPressed: _showCreatureFilterDialog,
                  tooltip: 'Filter creatures',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  color: _activeCreatureFilterCount == 0
                      ? null
                      : Theme.of(context).colorScheme.primary,
                  icon: Badge(
                    isLabelVisible: _activeCreatureFilterCount > 0,
                    label: Text('$_activeCreatureFilterCount'),
                    child: const Icon(Icons.filter_list),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<int>(
      canPop: !widget.editingRunningEncounter,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.editingRunningEncounter) _returnFromEditor();
      },
      child: _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final defaultNameLoad = _defaultNameLoad;
    if (defaultNameLoad != null) {
      return FutureBuilder<void>(
        future: defaultNameLoad,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return LayoutBuilder(
              builder: (context, constraints) => Scaffold(
                appBar: AppBar(
                  leading: _navigationMenuButton(constraints.maxWidth),
                ),
                body: Center(
                  child: Text(
                    'Could not load encounter names: ${snapshot.error}',
                  ),
                ),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return _buildLayout(context);
        },
      );
    }
    return _buildLayout(context);
  }

  Widget _buildLayout(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return ResponsiveLayout.isWide(
              constraints.maxWidth,
              breakpoint: ResponsiveBreakpoints.encounterBuilder,
            )
            ? _buildWide(context, constraints.maxWidth)
            : _buildNarrow(context, constraints.maxWidth);
      },
    );
  }

  // ---------- Wide: the original three-column layout ----------

  Widget _buildWide(BuildContext context, double availableWidth) {
    return Form(
      key: _formKey,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: AppColors.appBlack,
          scrolledUnderElevation: 0,
          leading: _navigationMenuButton(availableWidth),
          titleSpacing: 0,
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _searchBar(
                    'Search Players',
                    _playerSearchController,
                    (value) => setState(() => playerSearchTerm = value),
                    () => _visiblePlayers
                        .map<Widget>(
                          (player) => Text(
                            player.pName,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        )
                        .toList(),
                    false,
                  ),
                ),
              ),
              Flex(
                direction: Axis.horizontal,
                spacing: AppSpacing.spacingMedium,
                children: [
                  SizedBox(
                    width: 250,
                    child: TextFormField(
                      controller: _encounterNameController,
                      onSaved: _saveEncounterName,
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter an encounter name'
                          : null,
                      decoration: InputDecoration(
                        labelStyle: Theme.of(context).textTheme.bodyMedium,
                        labelText: 'Encounter Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: AppColors.background,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _catalogsLoaded ? _rollInitiative : null,
                    icon: const Icon(Symbols.casino, color: AppColors.primaryLite,),
                    tooltip: 'Roll Initiative',
                  ),
                  _actionButton('Save', _save),
                  if (!widget.editingRunningEncounter)
                    _actionButton('Start', _start),
                ],
              ),
              SizedBox(width: AppSpacing.spacingMedium),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _searchBar(
                    'Search Creatures',
                    _creatureSearchController,
                    (value) => setState(() => creatureSearchTerm = value),
                    () => _visibleCreatures
                        .map<Widget>(
                          (creature) => Text(
                            creature.name,
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        )
                        .toList(),
                    true,
                  ),
                ),
              ),
            ],
          ),
        ),
        body: Row(
          children: [
            Expanded(
              flex: 3,
              child: _playerList(
                const EdgeInsets.only(left: AppSpacing.spacingMedium, right: 8),
              ),
            ),
            Expanded(
              flex: 4,
              child: Column(
                children: [
                  Expanded(flex: 6, child: _encounterList()),
                  SizedBox(
                    height: 160,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: BoxBorder.fromLTRB(
                          left: BorderSide(color: AppColors.primary),
                          top: BorderSide(color: AppColors.primary),
                          right: BorderSide(color: AppColors.primary),
                        ),
                        color: AppColors.appBlack,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(AppSpacing.spacingMedium),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.spacingSmall),
                        child: _difficultyCalculator(),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      style: Theme.of(context).textTheme.bodyLarge,
                      expands: true,
                      maxLines: null,
                      textAlignVertical: TextAlignVertical.top,
                      controller: _encounterNotesController,
                      onSaved: _saveEncounterNotes,
                      decoration: InputDecoration(
                        label: NotesLabel(
                          label: 'Encounter Notes',
                          hasNotes:
                              currentEncounter.encounterNotes
                                  ?.trim()
                                  .isNotEmpty ==
                              true,
                        ),
                        alignLabelWithHint: true,
                        filled: true,
                        fillColor: AppColors.appBlack,
                        floatingLabelStyle: TextStyle(color: AppColors.primary),
                        border: OutlineInputBorder(
                          borderSide: BorderSide(color: AppColors.primary),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(AppSpacing.spacingMedium),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderSide: BorderSide(color: AppColors.primary),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(AppSpacing.spacingMedium),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderSide: BorderSide(
                            color: AppColors.primary,
                            width: 2,
                          ),
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(AppSpacing.spacingMedium),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: _creatureList(
                const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spacingMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Narrow: encounter is the main screen, lists are drawers ----------

  Widget _searchDrawer({
    required double availableWidth,
    required String hint,
    required TextEditingController controller,
    required ValueChanged<String> onSearch,
    required Widget list,
    bool showCreatureFilter = false,
  }) {
    return Drawer(
      width: ResponsiveLayout.drawerWidth(
        availableWidth,
        desktopWidth: drawerWidth,
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.spacingMedium),
              child: SizedBox(
                height: 40,
                child: Row(
                  children: [
                    Expanded(
                      child: SearchBar(
                        controller: controller,
                        hintText: hint,
                        onChanged: onSearch,
                      ),
                    ),
                    if (showCreatureFilter)
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: IconButton(
                          onPressed: _showCreatureFilterDialog,
                          tooltip: 'Filter creatures',
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          color: _activeCreatureFilterCount == 0
                              ? null
                              : Theme.of(context).colorScheme.primary,
                          icon: Badge(
                            isLabelVisible: _activeCreatureFilterCount > 0,
                            label: Text('$_activeCreatureFilterCount'),
                            child: const Icon(Icons.filter_list),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(child: list),
          ],
        ),
      ),
    );
  }

  Widget _buildNarrow(BuildContext context, double availableWidth) {
    const listPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.spacingMedium,
    );
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Form(
      key: _formKey,
      child: Scaffold(
        key: _scaffoldKey,
        appBar: AppBar(
          backgroundColor: AppColors.appBlack,
          scrolledUnderElevation: 0,
          leading: _navigationMenuButton(availableWidth),
          title: TextFormField(
            controller: _encounterNameController,
            onSaved: _saveEncounterName,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter an encounter name'
                : null,
            decoration: InputDecoration(
              labelStyle: Theme.of(context).textTheme.bodyMedium,
              labelText: 'Encounter Name',
              isDense: true,
              border: OutlineInputBorder(),
              filled: true,
              fillColor: AppColors.background,
            ),
          ),
          titleSpacing: 0,
          actions: keyboardVisible
              ? const []
              : [
                  IconButton(
                    iconSize: ResponsiveLayout.isMobilePlatform ? 22 : null,
                    tooltip: 'Players',
                    icon: const Icon(Symbols.people, color: AppColors.primaryLite,),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    hoverColor: AppColors.background,
                    style: ResponsiveLayout.isMobilePlatform
                        ? IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.all(8),
                            minimumSize: Size.zero,
                            visualDensity: VisualDensity.compact,
                          )
                        : null,
                  ),
                  IconButton(
                    iconSize: ResponsiveLayout.isMobilePlatform ? 22 : null,
                    tooltip: 'Bestiary',
                    icon: const Icon(Symbols.owl, color: AppColors.primaryLite,),
                    onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                    hoverColor: AppColors.background,
                    style: ResponsiveLayout.isMobilePlatform
                        ? IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.all(8),
                            minimumSize: Size.zero,
                            visualDensity: VisualDensity.compact,
                          )
                        : null,
                  ),
                  SizedBox(width: AppSpacing.spacingMin),
                  if (ResponsiveLayout.isMobilePlatform)
                    PopupMenuButton<void>(
                      tooltip: 'Encounter actions',
                      icon: const Icon(Symbols.arrow_drop_down, size: 38, color: AppColors.primaryLite,),
                      padding: const EdgeInsets.all(2),
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(
                          Radius.circular(AppSpacing.cornerRadiusMedium),
                        ),
                      ),
                      itemBuilder: (context) => [
                        PopupMenuItem<void>(
                          onTap: _save,
                          child: Text(
                            'Save',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        if (!widget.editingRunningEncounter)
                          PopupMenuItem<void>(
                            onTap: _start,
                            child: Text(
                              'Start',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        PopupMenuItem<void>(
                          enabled: _catalogsLoaded,
                          onTap: _rollInitiative,
                          child: Text(
                            'Roll',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    IconButton(
                      onPressed: _catalogsLoaded ? _rollInitiative : null,
                      hoverColor: AppColors.background,
                      icon: const Icon(Symbols.casino, color: AppColors.primaryLite,),
                      tooltip: 'Roll Initiative',
                      style: ResponsiveLayout.isMobilePlatform
                          ? IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.all(6),
                              minimumSize: Size.zero,
                              visualDensity: VisualDensity.compact,
                            )
                          : null,
                    ),
                    SizedBox(width: AppSpacing.spacingMin),
                    IconButton(
                      onPressed: _save,
                      icon: const Icon(Symbols.save, color: AppColors.primaryLite,),
                      hoverColor: AppColors.background,
                      tooltip: 'Save Encounter',
                      style: ResponsiveLayout.isMobilePlatform
                          ? IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: const EdgeInsets.all(6),
                              minimumSize: Size.zero,
                              visualDensity: VisualDensity.compact,
                            )
                          : null,
                    ),
                    // _actionButton('Save', _save),
                    const SizedBox(width: AppSpacing.spacingMin),
                    if (!widget.editingRunningEncounter) ...[
                      IconButton(
                        onPressed: _start,
                        icon: const Icon(Symbols.play_arrow, color: AppColors.primaryLite,),
                        tooltip: 'Start Encounter',
                        hoverColor: AppColors.background,
                        style: ResponsiveLayout.isMobilePlatform
                            ? IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                padding: const EdgeInsets.all(6),
                                minimumSize: Size.zero,
                                visualDensity: VisualDensity.compact,
                              )
                            : null,
                      ),
                      // _actionButton('Start', _start),
                      const SizedBox(width: AppSpacing.spacingMin),
                    ],
                  ],
                ],
        ),
        drawer: _searchDrawer(
          availableWidth: availableWidth,
          hint: 'Search Players',
          controller: _playerSearchController,
          onSearch: (value) => setState(() => playerSearchTerm = value),
          list: _playerList(listPadding),
        ),
        endDrawer: _searchDrawer(
          availableWidth: availableWidth,
          hint: 'Search Creatures',
          controller: _creatureSearchController,
          onSearch: (value) => setState(() => creatureSearchTerm = value),
          list: _creatureList(listPadding),
          showCreatureFilter: true,
        ),
        body: SafeArea(
          top: false,
          left: false,
          right: false,
          child: Column(
            children: [
              currentEncounter.combatants.isEmpty
                  ? Expanded(
                      flex: 6,
                      child: Center(
                        child: Text(
                          'No combatants yet.\nUse the buttons above to add players or creatures.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : Expanded(flex: 6, child: _encounterList()),
              SizedBox(
                height: 160,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: BoxBorder.fromLTRB(
                      left: BorderSide(color: AppColors.primary),
                      top: BorderSide(color: AppColors.primary),
                      right: BorderSide(color: AppColors.primary),
                    ),
                    color: AppColors.appBlack,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(AppSpacing.spacingMedium),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.spacingSmall),
                    child: _difficultyCalculator(),
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: TextFormField(
                  style: Theme.of(context).textTheme.bodyLarge,
                  expands: true,
                  maxLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  controller: _encounterNotesController,
                  onSaved: _saveEncounterNotes,
                  decoration: InputDecoration(
                    label: NotesLabel(
                      label: 'Encounter Notes',
                      hasNotes:
                          currentEncounter.encounterNotes?.trim().isNotEmpty ==
                          true,
                    ),
                    alignLabelWithHint: true,
                    filled: true,
                    fillColor: AppColors.appBlack,
                    floatingLabelStyle: TextStyle(color: AppColors.primary),
                    border: OutlineInputBorder(
                      borderSide: BorderSide(color: AppColors.primary),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(AppSpacing.spacingMedium),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppColors.primary),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(AppSpacing.spacingMedium),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(AppSpacing.spacingMedium),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
