import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'update_checker.dart';

typedef ReleaseLauncher = Future<bool> Function(Uri url);

Future<void> showUpdateDialog(
  BuildContext context,
  UpdateRelease release, {
  ReleaseLauncher? launcher,
}) {
  final open =
      launcher ?? (url) => launchUrl(url, mode: LaunchMode.externalApplication);
  String? error;
  bool opening = false;
  return showDialog<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Update available'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('GMDex ${release.tag} is available on GitHub.'),
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close', style: Theme.of(context).textTheme.bodyLarge),
          ),
          ElevatedButton(
            onPressed: opening
                ? null
                : () async {
                    setState(() {
                      opening = true;
                      error = null;
                    });
                    try {
                      final opened = await open(release.url);
                      if (!context.mounted) return;
                      setState(() {
                        opening = false;
                        if (!opened) error = 'Could not open the release page.';
                      });
                    } catch (exception) {
                      if (!context.mounted) return;
                      setState(() {
                        opening = false;
                        error = 'Could not open the release page: $exception';
                      });
                    }
                  },
            child: Text(
              'Open release page',
              style: opening
                  ? Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).disabledColor,
                    )
                  : Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    ),
  );
}

class StartupUpdateCheck extends StatefulWidget {
  const StartupUpdateCheck({
    super.key,
    required this.navigatorKey,
    required this.child,
    required this.controller,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final UpdateController controller;

  @override
  State<StartupUpdateCheck> createState() => _StartupUpdateCheckState();
}

class _StartupUpdateCheckState extends State<StartupUpdateCheck> {
  @override
  void initState() {
    super.initState();
    if (updateChecksSupported) {
      // Wait until the first frame so the app's Navigator is ready for a dialog.
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  Future<void> _check() async {
    if (!mounted) return;
    try {
      await widget.controller.run(() async {
        final release = await widget.controller.checker.automaticCheck();
        if (release == null ||
            !mounted ||
            !await widget.controller.checker.automaticEnabled()) {
          return;
        }
        final context = widget.navigatorKey.currentContext;
        if (!mounted || context == null || !context.mounted) {
          return;
        }
        final dialog = showUpdateDialog(context, release);
        await widget.controller.checker.markNotified(release);
        await dialog;
      });
    } catch (error, stack) {
      debugPrint('Automatic update check failed: $error\n$stack');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
