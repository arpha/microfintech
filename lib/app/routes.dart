import 'package:go_router/go_router.dart';
import 'package:microfintech/presentation/pages/auth/login_page.dart';
import 'package:microfintech/presentation/pages/auth/register_page.dart';
import 'package:microfintech/presentation/pages/profile/profile_page.dart';
import 'package:microfintech/presentation/pages/tenant/tenant_selection_page.dart';
import 'package:microfintech/presentation/pages/dashboard/dashboard_page.dart';
import 'package:microfintech/presentation/pages/dashboard/main_shell.dart';
import 'package:microfintech/presentation/pages/member/member_list_page.dart';
import 'package:microfintech/presentation/pages/contribution/contribution_list_page.dart';
import 'package:microfintech/presentation/pages/contribution/submit_payment_page.dart';
import 'package:microfintech/presentation/pages/arisan/arisan_list_page.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_list_page.dart';
import 'package:microfintech/presentation/pages/admin/pending_users_page.dart';
import 'package:microfintech/presentation/pages/admin/pending_payments_page.dart';
import 'package:microfintech/presentation/pages/admin/tenant_settings_page.dart';
import 'package:microfintech/presentation/pages/admin/tenant_settings_page.dart';
import 'package:microfintech/presentation/pages/emergency/emergency_alert_page.dart';
import 'package:microfintech/presentation/pages/emergency/emergency_overlay_page.dart';

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/login',
  refreshListenable: GoRouterRefreshStream(FirebaseAuth.instance.authStateChanges()),
  redirect: (context, state) {
    final isLoggedIn = FirebaseAuth.instance.currentUser != null;
    final isLoggingIn = state.matchedLocation == '/login' || state.matchedLocation == '/register';

    if (!isLoggedIn && !isLoggingIn) return '/login';
    // Redirect to Tenant Selection first (it will auto-forward to dashboard if prefs exist)
    if (isLoggedIn && isLoggingIn) return '/tenant-selection';

    return null;
  },
  routes: [
    // Auth Routes
    GoRoute(
      path: '/login',
      name: 'login',
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: '/register',
      name: 'register',
      builder: (context, state) => const RegisterPage(),
    ),
    
    // Tenant Selection
    GoRoute(
      path: '/tenant-selection',
      name: 'tenant-selection',
      builder: (context, state) => const TenantSelectionPage(),
    ),
    
    // Admin Routes
    GoRoute(
      path: '/pending-users',
      name: 'pending-users',
      builder: (context, state) => const PendingUsersPage(),
    ),
    GoRoute(
      path: '/pending-payments',
      name: 'pending-payments',
      builder: (context, state) => const PendingPaymentsPage(),
    ),
    GoRoute(
      path: '/tenant-settings',
      name: 'tenant-settings',
      builder: (context, state) => const TenantSettingsPage(),
    ),
    
    // Emergency Alert
    GoRoute(
      path: '/emergency-alert',
      name: 'emergency-alert',
      builder: (context, state) => const EmergencyAlertPage(),
    ),
    
    // Emergency Overlay (Full Screen)
    GoRoute(
      path: '/emergency-overlay',
      name: 'emergency-overlay',
      builder: (context, state) {
        final data = state.extra as Map<String, dynamic>? ?? {};
        return EmergencyOverlayPage(data: data);
      },
    ),
    
    // Payment submission
    GoRoute(
      path: '/submit-payment/bulk/:tenantId',
      name: 'submit-payment-bulk',
      builder: (context, state) {
        final ids = state.extra as List<String>;
        return SubmitPaymentPage(
          contributionIds: ids,
          tenantId: state.pathParameters['tenantId']!,
        );
      },
    ),
    GoRoute(
      path: '/submit-payment/:contributionId/:tenantId',
      name: 'submit-payment',
      builder: (context, state) => SubmitPaymentPage(
        contributionIds: [state.pathParameters['contributionId']!],
        tenantId: state.pathParameters['tenantId']!,
      ),
    ),
    
    // Main App Shell with Bottom Navigation
    ShellRoute(
      builder: (context, state, child) => MainShell(child: child),
      routes: [
        GoRoute(
          path: '/dashboard',
          name: 'dashboard',
          builder: (context, state) => const DashboardPage(),
        ),
        GoRoute(
          path: '/members',
          name: 'members',
          builder: (context, state) => const MemberListPage(),
        ),
        GoRoute(
          path: '/contributions',
          name: 'contributions',
          builder: (context, state) => const ContributionListPage(),
        ),
        GoRoute(
          path: '/arisan',
          name: 'arisan',
          builder: (context, state) => const ArisanListPage(),
        ),
        GoRoute(
          path: '/transactions',
          name: 'transactions',
          builder: (context, state) => const TransactionListPage(),
        ),
        GoRoute(
          path: '/profile',
          name: 'profile',
          builder: (context, state) => const ProfilePage(),
        ),
      ],
    ),
  ],
);

class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen(
      (dynamic _) => notifyListeners(),
    );
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
