import 'dart:math' as math;

/// One extra work or material expense line item added by a Partner during
/// an in-progress visit. Customers review and approve items before checkout.
class ExtraWorkItem {
  final String id;
  final String title;
  final String category;
  final String notes;
  final double amount;
  final String status; // 'pending_approval' | 'approved' | 'declined'
  final int addedAtMs;

  const ExtraWorkItem({
    required this.id,
    required this.title,
    required this.category,
    required this.notes,
    required this.amount,
    required this.status,
    required this.addedAtMs,
  });

  bool get isPending => status == 'pending_approval';
  bool get isApproved => status == 'approved';
  bool get isDeclined => status == 'declined';

  factory ExtraWorkItem.fromMap(Map<String, dynamic> raw) {
    final rawStatus = (raw['status'] ?? 'pending_approval').toString().trim();
    return ExtraWorkItem(
      id: (raw['id'] ?? '').toString().trim(),
      title: (raw['title'] ?? 'Extra Work').toString().trim(),
      category: (raw['category'] ?? 'Additional Work').toString().trim(),
      notes: (raw['notes'] ?? '').toString().trim(),
      amount: ((raw['amount'] ?? 0) as num).toDouble(),
      status: rawStatus.isNotEmpty ? rawStatus : 'pending_approval',
      addedAtMs: ((raw['addedAtMs'] ?? 0) as num).toInt(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'category': category,
      'notes': notes,
      'amount': amount,
      'status': status,
      'addedAtMs': addedAtMs,
    };
  }

  ExtraWorkItem copyWith({String? status}) {
    return ExtraWorkItem(
      id: id,
      title: title,
      category: category,
      notes: notes,
      amount: amount,
      status: status ?? this.status,
      addedAtMs: addedAtMs,
    );
  }
}

/// Pure itemized invoice calculator for a ServiceSphere booking document.
class JobBillBreakdown {
  final double basePrice;
  final List<ExtraWorkItem> items;
  final List<ExtraWorkItem> approvedItems;
  final List<ExtraWorkItem> pendingItems;
  final List<ExtraWorkItem> declinedItems;
  final double approvedExtraTotal;
  final double pendingExtraTotal;
  final double grandTotal;

  const JobBillBreakdown({
    required this.basePrice,
    required this.items,
    required this.approvedItems,
    required this.pendingItems,
    required this.declinedItems,
    required this.approvedExtraTotal,
    required this.pendingExtraTotal,
    required this.grandTotal,
  });

  bool get hasAddOns => items.isNotEmpty;
  bool get hasPendingApprovals => pendingItems.isNotEmpty;

  factory JobBillBreakdown.fromJobMap(Map<String, dynamic> data) {
    final rawList = data['extraWorkItems'];
    final items = <ExtraWorkItem>[];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is Map) {
          items.add(ExtraWorkItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }

    final approved = items.where((i) => i.isApproved).toList();
    final pending = items.where((i) => i.isPending).toList();
    final declined = items.where((i) => i.isDeclined).toList();

    final approvedTotal = approved.fold<double>(
      0.0,
      (sum, item) => sum + item.amount,
    );
    final pendingTotal = pending.fold<double>(
      0.0,
      (sum, item) => sum + item.amount,
    );

    final double recordedPrice = ((data['price'] ?? 0) as num).toDouble();
    final num? rawBase = data['basePrice'] as num?;
    final double basePrice = rawBase != null && rawBase.toDouble() > 0
        ? rawBase.toDouble()
        : math.max(0.0, recordedPrice - approvedTotal);

    return JobBillBreakdown(
      basePrice: basePrice,
      items: items,
      approvedItems: approved,
      pendingItems: pending,
      declinedItems: declined,
      approvedExtraTotal: approvedTotal,
      pendingExtraTotal: pendingTotal,
      grandTotal: basePrice + approvedTotal,
    );
  }
}
