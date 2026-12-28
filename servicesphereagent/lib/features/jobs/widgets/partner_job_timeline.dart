import 'package:flutter/material.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';

/// Compact 5-step horizontal progress indicator showing a ServiceSphere Partner
/// where a job stands from marketplace broadcast to wallet settlement.
class PartnerJobTimeline extends StatelessWidget {
  final String status;
  final String paymentStatus;
  final bool hasSubmittedQuote;

  const PartnerJobTimeline({
    super.key,
    required this.status,
    required this.paymentStatus,
    this.hasSubmittedQuote = false,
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
        return hasSubmittedQuote ? 1 : 0;
      default:
        return 0;
    }
  }

  String _stageHint(int step) {
    if (status == 'completed') {
      return 'Job completed · Earnings credited to wallet ledger';
    }
    if (status == 'in_progress') {
      if (paymentStatus == 'paid') {
        return 'Customer paid · Slide below & enter Completion Code';
      }
      if (paymentStatus == 'pending_payment') {
        return 'Payment requested · Waiting for customer checkout';
      }
      return 'Work in progress · Upload proof photo & request payment';
    }
    if (status == 'accepted') {
      return 'Confirmed · Slide below & verify Start Code on arrival';
    }
    if (step == 1) {
      return 'Quote submitted · Waiting for customer confirmation';
    }
    return 'Open request · Submit your price quote to compete';
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    if (status == 'cancelled') {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: c.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.red.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.cancel_outlined, size: 17, color: c.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'This service request was cancelled',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.red,
                ),
              ),
            ),
          ],
        ),
      );
    }

    const labels = ['Open', 'Quoted', 'Booked', 'Active', 'Done'];
    final currentStep = _resolveStep();
    final Color activeColor = switch (currentStep) {
      4 => c.primary,
      3 => paymentStatus == 'paid' ? c.primary : c.teal,
      2 => c.accentBlue,
      1 => c.amber,
      _ => c.indigo,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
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
                          : c.surfaceElevated),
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
                  fontSize: 10,
                  fontWeight:
                      i == currentStep ? FontWeight.w800 : FontWeight.w600,
                  color: reached ? c.textPrimary : c.textMuted,
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
          Text(
            _stageHint(currentStep),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: activeColor,
            ),
          ),
        ],
      ),
    );
  }
}
