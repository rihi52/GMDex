// Landing screen that routes into the encounter, player, and creature tools.
//
// The logo switches between compact and wide artwork using the available
// layout width so the home page works in narrow windows and on desktops.
import 'package:flutter/material.dart';
import 'package:gmdex/components/responsive_layout.dart';
import 'package:gmdex/pages/encounters_page.dart';
import 'package:gmdex/pages/players_page.dart';
import 'package:gmdex/pages/creatures_page.dart';
import 'package:gmdex/pages/spells_page.dart';
import 'package:gmdex/pages/settings.dart';
import 'package:gmdex/pages/session_page.dart';
import 'package:gmdex/models/session_mode_preference.dart';

/// Landing screen that routes into the encounter, player, and creature tools.
class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  static const List<String> buttons = [
    'Session Mode',
    'Encounters',
    'Players',
    'Bestiary',
    'Spells',
    'Settings',
  ];

  final List<Widget> pages = [
    const SessionModePage(),
    const EncountersPage(),
    const PlayersPage(),
    const CreaturesPage(),
    const SpellsPage(),
    const SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: sessionModeButtonEnabled,
      builder: (context, showSessionModeButton, _) {
        final buttonIndices = showSessionModeButton
            ? List.generate(buttons.length, (index) => index)
            : List.generate(buttons.length - 1, (index) => index + 1);
        return LayoutBuilder(
          builder: (context, constraints) {
            // Use the width of this page, which may be smaller than the display.
            final isNarrow = ResponsiveLayout.isNarrow(
              constraints.maxWidth,
              breakpoint: ResponsiveBreakpoints.navigation,
            );

            return Scaffold(
              body: SafeArea(
                top: false,
                left: false,
                right: false,
                bottom: isNarrow,
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (isNarrow)
                          Image.asset(
                            'assets/images/GMDex.png',
                            width: 250,
                            height: 250,
                            fit: BoxFit.contain, // Optional scaling behavior
                          ),
                        if (!isNarrow)
                          Image.asset(
                            'assets/images/GMDex_wide.png',
                            width: 500,
                            height: 200,
                            fit: BoxFit.contain, // Optional scaling behavior
                          ),
                        SizedBox(
                          height: 20,
                          width: isNarrow ? null : double.infinity,
                        ),
                        ...buttonIndices.map(
                          (index) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(250, 55),
                              ),
                              onPressed: () {
                                if (index == 0) {
                                  Navigator.pushNamed(context, '/session');
                                  return;
                                }
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => pages[index],
                                  ),
                                );
                              },
                              // => Navigator.push(
                              //   context,
                              //   MaterialPageRoute(
                              //     builder: (context) => pages[index],
                              //   ),
                              // ),
                              child: Text(buttons[index]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
