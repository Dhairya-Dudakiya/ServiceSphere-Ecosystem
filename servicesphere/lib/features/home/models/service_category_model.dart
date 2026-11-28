import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Data model for service categories shared across Customer & HQ feeds.
class ServiceCategory {
  final String name;
  final IconData icon;
  final Color color;

  const ServiceCategory({
    required this.name,
    required this.icon,
    required this.color,
  });

  /// Curated icon lookup so Material icon tree-shaking works in release builds.
  static final Map<int, IconData> knownIcons = <int, IconData>{
    Icons.water_drop.codePoint: Icons.water_drop,
    Icons.cleaning_services.codePoint: Icons.cleaning_services,
    Icons.electrical_services.codePoint: Icons.electrical_services,
    Icons.format_paint.codePoint: Icons.format_paint,
    Icons.microwave.codePoint: Icons.microwave,
    Icons.carpenter.codePoint: Icons.carpenter,
    Icons.ac_unit.codePoint: Icons.ac_unit,
    Icons.pest_control.codePoint: Icons.pest_control,
    Icons.security.codePoint: Icons.security,
    Icons.local_florist.codePoint: Icons.local_florist,
    Icons.local_shipping.codePoint: Icons.local_shipping,
    Icons.home_repair_service_rounded.codePoint:
        Icons.home_repair_service_rounded,
    Icons.plumbing_rounded.codePoint: Icons.plumbing_rounded,
    Icons.build_rounded.codePoint: Icons.build_rounded,
    Icons.work_outline_rounded.codePoint: Icons.work_outline_rounded,
  };

  factory ServiceCategory.fromMap(Map<String, dynamic> data) {
    final name = (data['name'] ?? 'Service').toString().trim();
    final int? iconCode = (data['iconCode'] as num?)?.toInt();
    final int? colorValue = (data['color'] as num?)?.toInt();

    final IconData resolvedIcon =
        (iconCode != null ? knownIcons[iconCode] : null) ??
        _inferIconFromName(name);
    final Color resolvedColor =
        colorValue != null ? Color(colorValue) : _inferColorFromName(name);

    return ServiceCategory(
      name: name,
      icon: resolvedIcon,
      color: resolvedColor,
    );
  }

  static IconData _inferIconFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('plumb')) return Icons.water_drop;
    if (lower.contains('clean')) return Icons.cleaning_services;
    if (lower.contains('electr')) return Icons.electrical_services;
    if (lower.contains('paint')) return Icons.format_paint;
    if (lower.contains('appliance')) return Icons.microwave;
    if (lower.contains('carpent')) return Icons.carpenter;
    if (lower.contains('ac') || lower.contains('cool')) return Icons.ac_unit;
    if (lower.contains('pest')) return Icons.pest_control;
    if (lower.contains('secur') || lower.contains('cctv')) return Icons.security;
    if (lower.contains('garden')) return Icons.local_florist;
    if (lower.contains('mov') || lower.contains('shift')) {
      return Icons.local_shipping;
    }
    return Icons.home_repair_service_rounded;
  }

  static Color _inferColorFromName(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('plumb')) return Colors.blue;
    if (lower.contains('clean')) return Colors.cyan;
    if (lower.contains('electr')) return Colors.orange;
    if (lower.contains('paint')) return Colors.purple;
    if (lower.contains('appliance')) return Colors.red;
    if (lower.contains('carpent')) return Colors.brown;
    if (lower.contains('ac')) return Colors.lightBlue;
    if (lower.contains('pest')) return Colors.green;
    if (lower.contains('garden')) return Colors.lightGreen;
    if (lower.contains('mov')) return Colors.deepOrange;
    return Colors.indigo;
  }
}

/// Default fallback categories shown if Firestore `categories` is empty.
const List<ServiceCategory> allServiceCategories = [
  ServiceCategory(name: 'Plumbing', icon: Icons.water_drop, color: Colors.blue),
  ServiceCategory(
    name: 'Cleaning',
    icon: Icons.cleaning_services,
    color: Colors.cyan,
  ),
  ServiceCategory(
    name: 'Electrical',
    icon: Icons.electrical_services,
    color: Colors.orange,
  ),
  ServiceCategory(
    name: 'Painting',
    icon: Icons.format_paint,
    color: Colors.purple,
  ),
  ServiceCategory(
    name: 'Appliance',
    icon: Icons.microwave,
    color: Colors.red,
  ),
  ServiceCategory(
    name: 'Carpentry',
    icon: Icons.carpenter,
    color: Colors.brown,
  ),
  ServiceCategory(
    name: 'AC Repair',
    icon: Icons.ac_unit,
    color: Colors.lightBlue,
  ),
  ServiceCategory(
    name: 'Pest Control',
    icon: Icons.pest_control,
    color: Colors.green,
  ),
  ServiceCategory(
    name: 'Home Security',
    icon: Icons.security,
    color: Colors.grey,
  ),
  ServiceCategory(
    name: 'Gardening',
    icon: Icons.local_florist,
    color: Colors.lightGreen,
  ),
  ServiceCategory(
    name: 'Moving',
    icon: Icons.local_shipping,
    color: Colors.deepOrange,
  ),
];

/// Builds the 7+1 home screen category grid from a full category list.
List<ServiceCategory> buildHomeGridCategories(List<ServiceCategory> source) {
  final homeCategories = source.take(7).toList();
  homeCategories.add(
    const ServiceCategory(
      name: 'More',
      icon: Icons.grid_view,
      color: Colors.grey,
    ),
  );
  return homeCategories;
}

List<ServiceCategory> getHomeScreenCategories() =>
    buildHomeGridCategories(allServiceCategories);

/// Streams dynamic categories from Firestore `categories`, falling back to
/// [allServiceCategories] when no categories exist in Firestore yet.
Stream<List<ServiceCategory>> streamServiceCategories() {
  return FirebaseFirestore.instance
      .collection('categories')
      .snapshots()
      .map((snapshot) {
        if (snapshot.docs.isEmpty) {
          return allServiceCategories;
        }
        return snapshot.docs
            .map((doc) => ServiceCategory.fromMap(doc.data()))
            .where((cat) => cat.name.isNotEmpty)
            .toList();
      });
}
