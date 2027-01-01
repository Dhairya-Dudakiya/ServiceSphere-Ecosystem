import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:servicesphereagent/core/services/agent_notification_service.dart';

/// Shared list of service categories across Partner Signup and Profile Setup.
class PartnerCategoryCatalog {
  static const List<String> quickSkills = [
    'Plumber',
    'Electrician',
    'Carpenter',
    'Painter',
    'Cleaner',
    'Appliance Repair',
    'HVAC Technician',
  ];

  static const List<String> suggestedCategories = [
    'Plumber',
    'Electrician',
    'Carpenter',
    'Painter',
    'Cleaner',
    'HVAC Technician',
    'Gardener',
    'Appliance Repair',
    'Pest Control',
    'Locksmith',
    'Mover',
    'Roofer',
  ];
}

/// Evaluates which core or optional details are still missing from a Partner's
/// Firestore document (`agents/{uid}`).
class PartnerProfileStatus {
  final List<String> missingRequired;
  final List<String> missingOptional;
  final bool isSkipped;

  const PartnerProfileStatus({
    required this.missingRequired,
    required this.missingOptional,
    required this.isSkipped,
  });

  factory PartnerProfileStatus.fromMap(Map<String, dynamic> data) {
    final name = (data['name'] ?? '').toString().trim();
    final phone = (data['phone'] ?? '').toString().trim();
    final category = (data['category'] ?? '').toString().trim();
    final address = (data['address'] ?? '').toString().trim();
    final skipped = data['profileSkipped'] == true;

    final requiredMissing = <String>[
      if (name.isEmpty) 'Full Name',
      if (phone.isEmpty) 'Phone Number',
      if (category.isEmpty) 'Primary Service Skill',
    ];

    final optionalMissing = <String>[
      if (address.isEmpty) 'Service Address',
    ];

    return PartnerProfileStatus(
      missingRequired: requiredMissing,
      missingOptional: optionalMissing,
      isSkipped: skipped,
    );
  }

  /// Auto-opens the setup screen right after Google sign-in if any required
  /// partner fields are missing and the user has not skipped yet.
  bool get shouldPromptSetupAfterLogin =>
      missingRequired.isNotEmpty && !isSkipped;

  /// Human-readable fields still needing completion in notifications & banners.
  List<String> get remainingItems {
    if (missingRequired.isEmpty && !isSkipped) return const [];
    return [
      ...missingRequired,
      if (missingRequired.isNotEmpty || isSkipped) ...missingOptional,
    ];
  }

  bool get hasPendingDetails => remainingItems.isNotEmpty;
}

/// Authentication & onboarding persistence helper for ServiceSphere Partners.
class AgentAuthService {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  GoogleSignIn get _googleSignIn => GoogleSignIn();

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );
    await AgentNotificationService().syncToken();
    return cred;
  }

  Future<UserCredential> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      throw Exception('Google sign-in was cancelled.');
    }

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;
    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final UserCredential userCredential =
        await _auth.signInWithCredential(credential);
    final User? user = userCredential.user;
    if (user == null) {
      throw Exception('Failed to sign in with Google.');
    }

    final agentRef = _firestore.collection('agents').doc(user.uid);
    final docSnapshot = await agentRef.get();

    if (!docSnapshot.exists) {
      await agentRef.set({
        'uid': user.uid,
        'name': (user.displayName ?? '').trim(),
        'email': (user.email ?? '').trim(),
        'photoUrl': (user.photoURL ?? '').trim(),
        'phone': '',
        'category': '',
        'address': '',
        'isVerified': false,
        'isOnline': false,
        'rating': 0.0,
        'jobsCompleted': 0,
        'profileSkipped': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      final existing = docSnapshot.data() ?? <String, dynamic>{};
      final updates = <String, dynamic>{};
      if ((existing['name'] ?? '').toString().trim().isEmpty &&
          (user.displayName ?? '').trim().isNotEmpty) {
        updates['name'] = user.displayName!.trim();
      }
      if ((existing['email'] ?? '').toString().trim().isEmpty &&
          (user.email ?? '').trim().isNotEmpty) {
        updates['email'] = user.email!.trim();
      }
      if ((existing['photoUrl'] ?? '').toString().trim().isEmpty &&
          (user.photoURL ?? '').trim().isNotEmpty) {
        updates['photoUrl'] = user.photoURL!.trim();
      }
      if (updates.isNotEmpty) {
        await agentRef.set(updates, SetOptions(merge: true));
    await AgentNotificationService().syncToken();
      }
    }

    await AgentNotificationService().initNotifications();
    return userCredential;
  }

  Future<void> savePartnerProfile({
    required String name,
    required String phone,
    required String category,
    String address = '',
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('You must be signed in to save partner details.');
    }

    final trimmedName = name.trim();
    if (trimmedName.isNotEmpty) {
      await user.updateDisplayName(trimmedName);
    }

    final agentRef = _firestore.collection('agents').doc(user.uid);
    final existing = await agentRef.get();

    final payload = <String, dynamic>{
      'uid': user.uid,
      'name': trimmedName,
      'email': (user.email ?? '').trim(),
      'phone': phone.trim(),
      'category': category.trim(),
      'address': address.trim(),
      'profileSkipped': false,
      'profileCompletedAt': FieldValue.serverTimestamp(),
      if (!existing.exists) ...{
        'photoUrl': (user.photoURL ?? '').trim(),
        'isVerified': false,
        'isOnline': false,
        'rating': 0.0,
        'jobsCompleted': 0,
        'createdAt': FieldValue.serverTimestamp(),
      },
    };

    await agentRef.set(payload, SetOptions(merge: true));
    await AgentNotificationService().syncToken();
  }

  Future<void> markProfileSetupSkipped({
    required List<String> remainingItems,
    String? name,
    String? phone,
    String? category,
    String? address,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final agentRef = _firestore.collection('agents').doc(user.uid);
    final updates = <String, dynamic>{
      'profileSkipped': true,
      'profileSkippedAt': FieldValue.serverTimestamp(),
      if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (category != null && category.trim().isNotEmpty)
        'category': category.trim(),
      if (address != null && address.trim().isNotEmpty)
        'address': address.trim(),
    };
    await agentRef.set(updates, SetOptions(merge: true));
    await AgentNotificationService().syncToken();

    final summary = remainingItems.isEmpty
        ? 'your partner details'
        : remainingItems.join(', ');

    try {
      await AgentNotificationService().showSystemAlert(
        id: 9001,
        title: 'Finish Your Partner Profile',
        body: 'Remaining to fill: $summary. Tap to complete anytime.',
        jobId: 'profile_setup',
      );
    } catch (e) {
      debugPrint('Skipped setup notification error: $e');
    }
  }

  Future<void> sendPasswordResetEmail({required String email}) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('agents')
            .doc(user.uid)
            .set({'fcmToken': FieldValue.delete()}, SetOptions(merge: true));
      }
      await _googleSignIn.signOut();
    } catch (e) {
      debugPrint('Partner sign-out cleanup error: $e');
    } finally {
      await _auth.signOut();
    }
  }
}
