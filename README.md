<p align="center">
<img src="assets/images/GMDex_wide.png" alt="GMDex logo" width="400" hspace="60">

<img src="assets/images/GMDex.png" alt="GMDex logo" width="200">
</p>

GMDex is a tool to help GM's of Dungeons and Dragons 5th Edition manage their tables. It features a bestiary database preloaded with the SRD creatures and spells, a custom creature creator, a player creator and database, an encounter builder, a combat tracker, and a json importer so you can bring your own monster library. It is built primarily for Windows, but does feature a mobile version, Linux version, and a Mac version (untested as I do not have a MacOS Device). Its features work offline and the database is stored locally. Optional update checks contact GitHub. <br><br>

## Features

- Session mode
  - Choose the players whose details stay visible during a session; change the selection at any time.
- Combat
  - Condition tracking - all combatants include a Conditions expansion to track all official statuses
  - Active turn highlighter option
  - Bring up creature statblocks and notes mid encounter
  - Pop out a live player-facing initiative list into a separate desktop window, supported on Windows, Linux, and macOS
  - Track encounter specific notes
  - The encounter place, including current hitpoints, intiative place, and conditions will be saved on Save & Exit in case a session ends mid combat
  - Live edits - edit your encounter in the middle of running it to add/remove combatants
  - View completed encounters in the combat tracker without editing them, including their notes, combatant details, and difficulty calculation

- Encounter building
  - The database includes all SRD creatures, and you can add your own
  - Filter creatures by one or more types
  - Add conditions in the encounter builder
  - Set intiative ahead of time
  - Up the quantity on a creature for multiple of the same creature to move on the same initiative or add multiple of the same creature for different initiative per creature
  - XP calculator included to help guide appropriate encounter building based on the players and creatures added to the combat
    - Both standard 2014 5th edition rules and the Flee, Mortals! (by MCDM) rules are included. This setting can be changed in the settings page
    - Creatures marked as allies are excluded from both difficulty calculations.
  - Add any notes you have for the encounter directly to it
- Bestiary
  - All SRD creatures are included, and you can import your own using the specified json format
  - Filter creatures by one or more types
  - Create your own custom creatures in the app
  - Add a prefilled Multiattack action using the creature editor checkbox
  - Copy and edit all creatures in the app, official and custom creatures
  - Edit leveled spells and slots under Spellcasting, and at-will or daily spells under Innate Spellcasting. Add daily frequencies using the dropdown and separate spell names with commas.
  - Add creature specific notes to any creature
- Player Database
  - Create and track players, including
    - Name
    - Class
    - Level
    - Hitpoints
    - Armor Class
    - Passive Perception
  - Players can be edited, copied, and created new
- Spells
  - All SRD spells are included, and you can import your own using the specified json format
  - Filter spells by one or more schools or show only ritual spells
  - Create new custom spells
  - Set or remove the ritual tag when creating, copying, or editing a spell
  - Can be pulled up from a creature's statblock in the database or in an encounter
  - Newly created creatures with spells will be linked to database spells if they exist

## Install and Update

Download from the [releases](https://github.com/rihi52/GMDex/releases) section and follow the directions for your device below.

GMDex checks GitHub for stable releases at startup by default. Each new release is announced once in the app. In Settings under **Updates**, you can disable automatic checks or select **Check for updates** at any time. Checking requires an internet connection, but all existing features remain available offline. The notification can open the release page in your browser; GMDex never downloads or installs updates itself.

### Android

 1. Download GMDex_vX_X_X.apk
 2. Open downloads folder
 3. Tap on the APK file
 4. Tap install or update
You may have to grant permission to install as android defaults to only allowing installs from the play store. Your database will be preserved on updating.

### Windows

 1. Download GMDex_windows-x86_64_vX_X_X.zip
 2. Extract the files to your desktop, documents, or wherever you want to store the program.
 3. Execute GMDex.exe (if you have extensions hidden it will just show as GMDex)
You may have to turn off Smart App Control on first execution if it is enabled.
I would recommend making a shortcut to the executable on your desktop.
To update, follow the same steps as to install and overwrite all of the old files. Your database will be preserved. Your shortcut and/or pin will still work as long as the update is in the same location.

### Linux

 1. Download GMDex-linux-x86_64_vX_X_X.tar.gz
 2. Extract the files to a location of your choice
 3. To add GMDex to your app menu, open the extracted `bundle` folder in a terminal and run `./install.sh`. You can also run `./GMDex` directly from that folder without installing.
To update, extract the new archive and run its `bundle/install.sh` again. Your database will be preserved.
My testing has been on Ubuntu 24.04.5 LTS

### Mac

Instructions to come pending me gaining access to a Mac device

### Build from source

Install the [Flutter SDK](https://docs.flutter.dev/get-started/install) (Flutter 3.38.2 or newer) and the native tools required for your target platform. Check your setup with `flutter doctor`.

```sh
git clone https://github.com/rihi52/GMDex.git
cd GMDex
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

Build a release version for your platform:

```sh
flutter build apk --release       # Android
flutter build windows --release   # Windows
flutter build linux --release     # Linux
flutter build macos --release     # macOS
```

The build output is placed in the `build/` directory. Each target requires its platform's development tools; for example, Windows builds require Visual Studio with the Desktop development with C++ workload.

To package the Linux bundle for release after building:

```sh
tar -czf GMDex-linux-x86_64_vX_X_X.tar.gz -C build/linux/x64/release bundle
```

## Statblock printing

Statblocks can be printed on Android, Windows, Linux, and macOS. Windows uses the app's printer and paper selection dialog; the other platforms use their native print dialog.

In Settings under **Print Options**, choose a default style and width. **Compact** fits three columns within the page margins and reduces font sizes by two points, while **Full** uses the normal printable layout. A single Compact statblock is left-aligned. Previously saved Half settings fall back to Full.

In the bestiary, enable **Select** to choose multiple creatures. Review the selection beside the list (or using the review button on smaller screens), then use **Print** to print them together. Compact batches are sorted shortest to longest, and arranged in groups of up to three columns; long statblocks continue in the same column on subsequent pages, and the next group starts on a fresh page. Full statblocks each start on a new page. Selections remain when searching or filtering and are cleared when select mode is turned off.

## Database backups

Use **Export Entire Database** in Settings to create a portable JSON backup named with its export date (`YYYYMMDD`), and **Import Entire Database** to replace the current local data from that backup. The backup includes players, creatures, encounters, notes, and all related records. Importing replaces all current database records; export a backup before importing if you may need to restore them. If a backup's export time is older than the current database snapshot time, the app displays both times and asks for confirmation before replacing data.

On startup and when restoring a backup, the app automatically replaces bare `{@recharge}` tags left by older bestiary imports with `Recharge 6` in bestiary display fields. Notes and original spell data are unchanged.

Database backups can be moved from platform to platform. For example, I use the windows, linux, and android version. When I am done working in one version, I export the entire database and upload it to my google drive. I then download that to the next device I use GMDex on and import the database.

The JSON format is versioned and retains record IDs so encounter references remain intact:

```json
{
  "format": "gmdex-database-backup",
  "version": 1,
  "databaseSchemaVersion": 19,
  "exportedAt": "2026-11-01T10:18:55.141Z",
  "tables": {
    "legendary_groups": [],
    "players": [],
    "encounters": [],
    "encounter_creatures": [],
    "encounter_players": [],
    "creature_actions": [],
    "creature_traits": [],
    "creature_spellcastings": [],
    "creature_spells": [],
    "creature_saves": [],
    "creature_skills": [],
    "creature_senses": [],
    "creature_languages": [],
    "creature_environments": [],
    "legendary_group_entries": [],
    "creatures": [],
    "notes": []
  }
}
```

Each table value is an array of database rows. The example lists every table; the exported backup includes the row data for each. Row IDs are retained so encounter references remain intact, and date columns use ISO-8601 strings. Import accepts backups from this or an older database schema version supported by the app.

## Desktop Screenshots

![image](assets/homepage.png)

![image](assets/sessionmode.png)

![image](assets/creaturelookup.png)

![image](assets/print.png)

![image](assets/multiprint.png)

![image](assets/creaturecreate.png)

![image](assets/playerdatabase.png)

![image](assets/encounterbuilder.png)

![image](assets/encounterdatabase.png)

![image](assets/encounterrunner.png)

![image](assets/encountercomplete.png)

![image](assets/encounterviewer.png)

![image](assets/playerinitiative.png)

![image](assets/settingspage.png)

![image](assets/playercreator.png)

![image](assets/spelldatabase.png)

## Mobile Screenshots

<table>
  <tr>
    <td><img src="assets/mobilehome.png" width="160" alt="Mobile homepage"></td>
    <td><img src="assets/mobilebestiary.png" width="160" alt="Mobile bestiary"></td>
    <td><img src="assets/mobilecreaturecreate.png" width="160" alt="Mobile creature creator"></td>
    <td><img src="assets/mobileplayer.png" width="160" alt="Mobile player page"></td>
  </tr>
  <tr>
    <td><img src="assets/mobileencounter.png" width="160" alt="Mobile encounter builder"></td>
    <td><img src="assets/mobileencounterdb.png" width="160" alt="Mobile encounter database"></td>
    <td><img src="assets/mobileruncombat.png" width="160" alt="Mobile combat runner"></td>
    <td><img src="assets/mobilesettings.png" width="160" alt="Mobile settings"></td>
  </tr>
  <tr>
    <td><img src="assets/mobilestatblockcombat.png" width="160" alt="Mobile encounter builder"></td>
    <td><img src="assets/mobileplayercreate.png" width="160" alt="Mobile encounter database"></td>
    <td><img src="assets/mobilespell.png" width="160" alt="Mobile combat runner"></td>
    <td><img src="assets/mobilespelldb.png" width="160" alt="Mobile settings"></td>
  </tr>
  <tr>
    <td><img src="assets/printdialog.png" width="160" alt="Mobile encounter builder"></td>
    <td><img src="assets/mobilesessionpick.png" width="160" alt="Mobile encounter database"></td>
    <td><img src="assets/mobilesession.png" width="160" alt="Mobile combat runner"></td>
    <td><img src="assets/mobilemultiprint.png" width="160" alt="Mobile settings"></td>
  </tr>
</table>

## Json Structure

The JSON formats supported by this importer are based on the 5etools bestiary and spell data files. You can import compatible data files from 5etools. However, you are responsible for ensuring that any data you download or import is content you are legally entitled to use, in accordance with applicable local laws.

### Bestiary

Creature import files need to be JSON objects with a top-level `monster` array. Each item in that array describes the creature. The importer requires a creature name, armor class (`ac`), and hit points (`hp`); the other fields are optional. `ac` can be a number or an array, and `hp` should be an object with an `average` value and optional `formula`.

See [template.json](template.json) for a complete, editable example. It includes common stat block fields, a trait, an action, and spellcasting. Remove optional fields you don't need, or add more creature objects to the `monster` array. Creature entries use the 5etools-style bestiary format; traits and actions use `name` and `entries` fields.

### Spells

Spell import files need to be JSON objects with a top-level `spell` array. Each item in that array describes one spell. The importer requires `name`, `source`, `level`, and `school`; other spell fields are optional. Use a numeric `level` from 0 to 9 (`0` for a cantrip) and a school code such as `A` for Abjuration or `V` for Evocation.

See [spell-template.json](spell-template.json) for an editable example in the same format as [spells-srd.json](assets/spells-srd.json). Replace the example values and add or remove optional fields as needed, or add more spell objects to the `spell` array.

## AI Disclosure

AI was used in learning Dart\Flutter and to help code the backend (database and read\write functionality).

### SRD License Information

This work includes material taken from the System Reference Document 5.1 (“SRD 5.1”) by Wizards of the Coast LLC and available at <https://dnd.wizards.com/resources/systems-reference-document>. The SRD 5.1 is licensed under the Creative Commons Attribution 4.0 International License available at <https://creativecommons.org/licenses/by/4.0/legalcode>.
