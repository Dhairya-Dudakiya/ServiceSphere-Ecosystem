import 'package:flutter/material.dart';
import 'package:servicespherehq/features/job/screens/jobs_hub_screen.dart';

/// Ledger screen backed by [JobsHubScreen] defaulting to the All Jobs tab.
class AllJobsScreen extends StatelessWidget {
  final VoidCallback? onBack;

  const AllJobsScreen({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return JobsHubScreen(
      initialSubTab: 3,
      onBack: onBack ?? () => Navigator.of(context).maybePop(),
    );
  }
}
