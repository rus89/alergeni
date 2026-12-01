// ABOUTME: Opens external links and email with a selectable, copyable fallback.
// ABOUTME: Keeps destinations accessible when no browser or email app can open them.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:udahni/core/services/external_actions.dart';

class ExternalLinkTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Uri uri;

  const ExternalLinkTile({
    super.key,
    required this.title,
    required this.icon,
    required this.uri,
  });

  static Future<void> open(BuildContext context, Uri uri) async {
    try {
      if (await context.read<ExternalActions>().openLink(uri)) return;
    } catch (_) {
      // The destination remains usable when a platform handler is unavailable.
    }
    if (!context.mounted) return;
    final destination = uri.scheme == 'mailto' ? uri.path : uri.toString();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Otvaranje nije uspelo'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kopirajte ili označite adresu i otvorite je ručno.'),
              const SizedBox(height: 12),
              SelectableText(destination),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Zatvori'),
          ),
          TextButton(
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: destination));
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Adresa je kopirana')),
                );
              } catch (_) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Kopiranje nije uspelo. Označite adresu ručno.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Kopiraj adresu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(uri.scheme == 'mailto' ? uri.path : uri.toString()),
    trailing: const Icon(Icons.open_in_new),
    onTap: () => open(context, uri),
  );
}
