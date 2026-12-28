import 'package:flutter/material.dart';
import 'package:servicesphere/core/theme/app_theme.dart';

/// Compact 5-step horizontal progress indicator visualizing the lifecycle of
/// a ServiceSphere booking from request creation to completion.
class JobStatusTimeline extends StatelessWidget {
  final String status;
  final String paymentStatus;
  final bool hasQuotes;

  const JobStatusTimeline({
    super.key,
    required this.status,
    required this.paymentStatus,
    this.hasQuotes = false,
  });

  int _resolveStep() {
    switch (status) {
      case 'completed':
        return 4;
      case 'in_progress':
        return 3;
      case 'accepted':
        return 2;
      case 'pending_approval':
        return 1;
      case 'pending':
      case 'pending_quote':
        return hasQuotes ? 1 : 0;
      default:
        return 0;
    }
  }

  String _stageHint(int step) {
    if (status == 'completed') return 'Service completed successfully';
    if (status == 'in_progress') {
      if (paymentStatus == 'pending_payment') {
        return 'Work proof submitted · Choose Online or Cash payment';
      }
      if (paymentStatus == 'paid') {
        return 'Payment verified · Share Completion Code after checking work';
      }
      return 'Partner is currently working on your task';
    }
    if (status == 'accepted') {
      return 'Partner confirmed · Share Start Code upon arrival';
    }
    if (step == 1) {
      return 'Compare live quotes and choose your preferred partner';
    }
    return 'Matching verified nearby professionals for quotes';
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);

    if (status == 'cancelled') {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: c.red.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.red.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Icon(Icons.cancel_outlined, size: 16, color: c.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'This service request was cancelled',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: c.red,
                ),
              ),
            ),
          ],
        ),
      );
    }

    const labels = ['Posted', 'Quoted', 'Booked', 'Active', 'Done'];
    final currentStep = _resolveStep();
    final Color activeColor = switch (currentStep) {
      4 => c.emerald,
      3 => paymentStatus == 'pending_payment' ? c.teal : c.amber,
      2 => c.accentBlue,
      1 => c.indigo,
      _ => c.primary,
    };

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(labels.length * 2 - 1, (rawIndex) {
              if (rawIndex.isOdd) {
                final stepBefore = rawIndex ~/ 2;
                final filled = stepBefore < currentStep;
                return Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    height: 2.5,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: filled ? activeColor : c.borderStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                );
              }

              final stepIndex = rawIndex ~/ 2;
              final done = stepIndex < currentStep ||
                  (currentStep == 4 && stepIndex == 4);
              final isCurrent = stepIndex == currentStep && currentStep < 4;

              return Container(
                width: isCurrent ? 18 : 14,
                height: isCurrent ? 18 : 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? activeColor
                      : (isCurrent
                          ? activeColor.withValues(alpha: 0.16)
                          : c.surface),
                  border: Border.all(
                    color: (done || isCurrent) ? activeColor : c.borderStrong,
                    width: isCurrent ? 2 : 1.5,
                  ),
                ),
                child: done
                    ? const Icon(
                        Icons.check_rounded,
                        size: 10,
                        color: Colors.white,
                      )
                    : (isCurrent
                        ? Center(
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: activeColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null),
              );
            }),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(labels.length, (i) {
              final reached = i <= currentStep;
              return Text(
                labels[i],
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: i == currentStep
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: reached ? c.textPrimary : c.textMuted,
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(
            _stageHint(currentStep),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: activeColor,
            ),
          ),
        ],
      ),
    );
  }
}
