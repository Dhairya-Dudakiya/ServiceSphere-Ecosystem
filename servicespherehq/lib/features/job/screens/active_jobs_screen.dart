import 'package:flutter/material.dart';
import 'package:servicespherehq/features/job/screens/jobs_hub_screen.dart';

/// Active operations screen backed by [JobsHubScreen] defaulting to Live jobs.
class ActiveJobsScreen extends StatelessWidget {
  final VoidCallback? onBack;

  const ActiveJobsScreen({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return JobsHubScreen(
      initialSubTab: 0,
      onBack: onBack ?? () => Navigator.of(context).maybePop(),
    );
  }
}
