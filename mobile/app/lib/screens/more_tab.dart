import 'package:flutter/material.dart';

import '../state/app_theme_controller.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key});

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'MSpot',
      applicationVersion: 'MVP',
      children: const <Widget>[
        Text(
          'MSpot helps UMich students discover and share study spots across campus.',
        ),
      ],
    );
  }

  void _showDataDisclaimer(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext context) {
        return const SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Data disclaimer',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 8),
                Text(
                  'Spots are community-submitted and may become outdated. '
                  'Use your own judgment before relying on availability, noise, '
                  'or safety conditions. Submitted content and reports may be '
                  'retained for moderation and safety review.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showContact(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Contact / report issue'),
          content: const Text(
            'Email the moderation team at support@mspot.dev to report issues '
            'or request data corrections.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: AppThemeController.instance.themeMode,
        builder: (
          BuildContext context,
          ThemeMode mode,
          Widget? child,
        ) {
          final bool darkModeEnabled = mode == ThemeMode.dark;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Text(
                'More',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Card(
                child: SwitchListTile(
                  title: const Text('Dark mode toggle'),
                  subtitle: const Text('Switch app appearance for low-light use.'),
                  value: darkModeEnabled,
                  onChanged: AppThemeController.instance.setDarkMode,
                ),
              ),
              Card(
                child: ListTile(
                  title: const Text('About'),
                  subtitle: const Text('Learn what MSpot is for.'),
                  trailing: const Icon(Icons.info_outline),
                  onTap: () => _showAbout(context),
                ),
              ),
              Card(
                child: ListTile(
                  title: const Text('Data disclaimer'),
                  subtitle: const Text('Understand data freshness and limitations.'),
                  trailing: const Icon(Icons.gavel_outlined),
                  onTap: () => _showDataDisclaimer(context),
                ),
              ),
              Card(
                child: ListTile(
                  title: const Text('Contact / report issue link'),
                  subtitle: const Text('Reach moderation support.'),
                  trailing: const Icon(Icons.support_agent_outlined),
                  onTap: () => _showContact(context),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
