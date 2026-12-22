import 'package:flutter/material.dart';

import '../../core/services/ads_service.dart';

/// Reopens Google's consent form, to change what was agreed to for ads.
/// Shown only where the law requires the choice, such as Europe.
class PrivacyChoicesTile extends StatelessWidget {
  /// For tests.
  final AdsService? service;

  const PrivacyChoicesTile({super.key, this.service});

  @override
  Widget build(BuildContext context) {
    final ads = service ?? AdsService.instance;
    return ValueListenableBuilder(
      valueListenable: ads.status,
      builder: (context, status, _) => !status.privacyOptionsRequired
          ? const SizedBox.shrink()
          : ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune, size: 20),
              title: const Text('Privacy choices'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                if (await ads.showPrivacyOptions()) return;
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Privacy choices could not be opened. Try again later.',
                    ),
                  ),
                );
              },
            ),
    );
  }
}
