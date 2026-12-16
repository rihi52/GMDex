import 'package:flutter/material.dart';

Future<bool> confirmExitWithoutSaving(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Exit without saving?'),
      content: const Text('Changes to this encounter will be lost.'),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(
            'Cancel',
            style: Theme.of(dialogContext).textTheme.bodyLarge,
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'Exit without saving',
            style: Theme.of(dialogContext).textTheme.bodyLarge,
          ),
        ),
      ],
    ),
  );
  return confirmed == true;
}
