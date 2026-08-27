import 'package:go_router/go_router.dart';
import 'package:microfintech/presentation/pages/auth/login_page.dart';
import 'package:microfintech/presentation/pages/auth/register_wizard_page.dart';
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
import 'package:microfintech/presentation/pages/admin/broadcast_page.dart';
import 'package:microfintech/presentation/pages/admin/broadcast_detail_page.dart';
import 'package:microfintech/presentation/pages/emergency/emergency_alert_page.dart';
import 'package:microfintech/presentation/pages/emergency/emergency_overlay_page.dart';
import 'package:microfintech/presentation/pages/onboarding/onboarding_page.dart';
import 'package:microfintech/presentation/pages/profile/audit_log_page.dart';
import 'package:microfintech/data/models/poll_model.dart';
import 'package:microfintech/presentation/pages/poll/poll_list_page.dart';
import 'package:microfintech/presentation/pages/poll/create_poll_page.dart';
import 'package:microfintech/presentation/pages/poll/poll_detail_page.dart';
import 'package:microfintech/presentation/pages/event/event_list_page.dart';
import 'package:microfintech/presentation/pages/event/create_event_page.dart';
import 'package:microfintech/presentation/pages/event/event_detail_page.dart';
import 'package:microfintech/presentation/pages/finance/finance_dashboard_page.dart';
import 'package:microfintech/data/models/product_model.dart';
import 'package:microfintech/presentation/pages/marketplace/marketplace_list_page.dart';
import 'package:microfintech/presentation/pages/marketplace/add_edit_product_page.dart';
import 'package:microfintech/presentation/pages/marketplace/product_detail_page.dart';
import 'package:microfintech/presentation/pages/marketplace/my_products_page.dart';
import 'package:microfintech/presentation/pages/marketplace/my_orders_page.dart';
import 'package:microfintech/presentation/pages/qr_tab_page.dart';
import 'package:microfintech/presentation/pages/task/task_list_page.dart';
import 'package:microfintech/presentation/pages/task/task_detail_page.dart';
import 'package:microfintech/presentation/pages/task/add_edit_task_page.dart';
import 'package:microfintech/data/models/task_model.dart';
import 'package:microfintech/presentation/pages/feed/feed_page.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/login',
  refreshListenable: GoRouterRefreshStream(FirebaseAuth.instance.authStateChanges()),
  redirect: (context, state) {
    final isLoggedIn = FirebaseAuth.instance.currentUser != null;
    final isLoggingIn = state.matchedLocation == '/login' || state.matchedLocation == '/register';
    final isOnboarding = state.matchedLocation == '/onboarding';

    if (!isLoggedIn && !isLoggingIn && !isOnboarding) return '/login';
    // Redirect to Tenant Selection first (it will auto-forward to dashboard if prefs exist)
    if (isLoggedIn && isLoggingIn) return '/tenant-selection';

    return null;
  },
  routes: [
    // Onboarding
    GoRoute(
      path: '/onboarding',
      name: 'onboarding',
      builder: (context, state) => const OnboardingPage(),
    ),
    // Auth Routes
    GoRoute(
      path: '/login',
      name: 'login',
      builder: (context, state) => const LoginPage(),
    ),
    GoRoute(
      path: '/register',
      name: 'register',
      builder: (context, state) => const RegisterWizardPage(),
    ),
    
    // Tenant Selection
    GoRoute(
      path: '/tenant-selection',
      name: 'tenant-selection',
      builder: (context, state) {
        final force = state.uri.queryParameters['force'] == 'true';
        return TenantSelectionPage(forceSelection: force);
      },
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
    
    // Audit Logs
    GoRoute(
      path: '/audit-logs',
      name: 'audit-logs',
      builder: (context, state) {
        final tenantId = state.uri.queryParameters['tenantId']!;
        final memberId = state.uri.queryParameters['memberId'];
        return AuditLogPage(tenantId: tenantId, memberId: memberId);
      },
    ),
    
    // Polls Subpages
    GoRoute(
      path: '/polls/create',
      name: 'polls-create',
      builder: (context, state) => const CreatePollPage(),
    ),
    GoRoute(
      path: '/polls/edit',
      name: 'polls-edit',
      builder: (context, state) {
        final poll = state.extra as PollModel;
        return CreatePollPage(poll: poll);
      },
    ),
    GoRoute(
      path: '/polls/:pollId',
      name: 'poll-detail',
      builder: (context, state) => PollDetailPage(
        pollId: state.pathParameters['pollId']!,
      ),
    ),
    
    // Events Subpages
    GoRoute(
      path: '/events/create',
      name: 'events-create',
      builder: (context, state) => const CreateEventPage(),
    ),
    GoRoute(
      path: '/events/:eventId',
      name: 'event-detail',
      builder: (context, state) => EventDetailPage(
        eventId: state.pathParameters['eventId']!,
      ),
    ),


    GoRoute(
      path: '/marketplace/add',
      name: 'marketplace-add',
      builder: (context, state) => const AddEditProductPage(),
    ),
    GoRoute(
      path: '/marketplace/edit',
      name: 'marketplace-edit',
      builder: (context, state) {
        final product = state.extra as ProductModel;
        return AddEditProductPage(product: product);
      },
    ),
    GoRoute(
      path: '/marketplace/detail/:productId',
      name: 'product-detail',
      builder: (context, state) => ProductDetailPage(
        productId: state.pathParameters['productId']!,
      ),
    ),
    GoRoute(
      path: '/marketplace/my-items',
      name: 'my-products',
      builder: (context, state) => const MyProductsPage(),
    ),
    GoRoute(
      path: '/marketplace/my-orders',
      name: 'my-orders',
      builder: (context, state) => const MyOrdersPage(),
    ),
    
    // Tasks
    GoRoute(
      path: '/tasks/add',
      name: 'tasks-add',
      builder: (context, state) => const AddEditTaskPage(),
    ),
    GoRoute(
      path: '/tasks/edit',
      name: 'tasks-edit',
      builder: (context, state) {
        final task = state.extra as TaskModel;
        return AddEditTaskPage(task: task);
      },
    ),
    GoRoute(
      path: '/tasks/detail/:taskId',
      name: 'tasks-detail',
      builder: (context, state) => TaskDetailPage(
        taskId: state.pathParameters['taskId']!,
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
          path: '/marketplace',
          name: 'marketplace',
          builder: (context, state) => const MarketplaceListPage(),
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
          path: '/polls',
          name: 'polls',
          builder: (context, state) => const PollListPage(),
        ),
        GoRoute(
          path: '/events',
          name: 'events',
          builder: (context, state) => const EventListPage(),
        ),
        GoRoute(
          path: '/arisan',
          name: 'arisan',
          builder: (context, state) => const ArisanListPage(),
        ),
        GoRoute(
          path: '/feed',
          name: 'feed',
          builder: (context, state) => const _FeedPageWrapper(),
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
        GoRoute(
          path: '/qr-code',
          name: 'qr-code',
          builder: (context, state) => const QrTabPage(),
        ),
        GoRoute(
          path: '/finance/dashboard',
          name: 'finance-dashboard',
          builder: (context, state) => const FinanceDashboardPage(),
        ),
        GoRoute(
          path: '/emergency-alert',
          name: 'emergency-alert',
          builder: (context, state) {
            final tenantId = state.extra as String?;
            return EmergencyAlertPage(tenantId: tenantId);
          },
        ),
        GoRoute(
          path: '/tasks',
          name: 'tasks',
          builder: (context, state) => const TaskListPage(),
        ),
        // Admin Routes moved here to show Bottom Nav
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
          builder: (context, state) {
            final action = state.uri.queryParameters['action'];
            return TenantSettingsPage(initialAction: action);
          },
        ),
        GoRoute(
          path: '/broadcast',
          name: 'broadcast',
          builder: (context, state) => const BroadcastPage(),
        ),
        GoRoute(
          path: '/broadcasts/:broadcastId',
          name: 'broadcast-detail',
          builder: (context, state) => BroadcastDetailPage(
            broadcastId: state.pathParameters['broadcastId']!,
          ),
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

class _FeedPageWrapper extends StatelessWidget {
  const _FeedPageWrapper({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final tenantId = TenantService.instance.currentTenantId;
    final user = UserService.instance.currentUser;
    
    if (tenantId == null || user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    
    final roleService = RoleService(user);
    final memberId = roleService.linkedMemberId;
    
    if (memberId == null) {
      return const Scaffold(
        body: Center(child: Text('Member tidak ditemukan')),
      );
    }
    
    return FeedPage(
      tenantId: tenantId,
      memberId: memberId,
      roleService: roleService,
    );
  }
}
