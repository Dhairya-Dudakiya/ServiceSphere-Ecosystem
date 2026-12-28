import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:servicesphereagent/features/auth/screens/agent_login_screen.dart';
import 'package:servicesphereagent/features/auth/screens/agent_profile_setup_screen.dart';
import 'package:servicesphereagent/features/auth/services/auth_services.dart';
import 'package:servicesphereagent/features/dashboard/agent_home_screen.dart';

class AgentAuthGate extends StatelessWidget {
  const AgentAuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return const AgentLoginScreen();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('agents')
              .doc(user.uid)
              .snapshots(),
          builder: (context, agentSnapshot) {
            if (agentSnapshot.connectionState == ConnectionState.waiting &&
                !agentSnapshot.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final data = agentSnapshot.data?.data() ?? <String, dynamic>{};
            final status = PartnerProfileStatus.fromMap(data);

            if (status.shouldPromptSetupAfterLogin) {
              return const AgentProfileSetupScreen();
            }

            return const AgentHomeScreen();
          },
        );
      },
    );
  }
}
