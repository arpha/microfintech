import 'package:microfintech/data/models/user_model.dart';

/// Service to check role-based permissions
class RoleService {
  final UserModel? currentUser;

  RoleService(this.currentUser);

  // Check if user is admin (ketua or bendahara)
  bool get isAdmin => currentUser?.isAdmin ?? false;

  // Check if user is regular member
  bool get isMember => currentUser?.isMember ?? false;

  // Check if user is pending approval
  bool get isPending => currentUser?.isPending ?? false;

  // === Feature Permissions ===

  /// Can view all members list
  bool get canViewAllMembers => isAdmin;

  /// Can add/edit/delete members
  bool get canManageMembers => currentUser?.isKetua ?? false;

  /// Can generate monthly contributions
  bool get canGenerateContributions => isAdmin;

  /// Can confirm payment for any member
  bool get canConfirmPayments => isAdmin;

  /// Can view all contributions (not just own)
  bool get canViewAllContributions => isAdmin;

  /// Can create arisan and manage rounds
  bool get canManageArisan => isAdmin;

  /// Can perform arisan draw
  bool get canDrawArisan => isAdmin;

  /// Can view all transactions
  bool get canViewAllTransactions => isAdmin;

  /// Can export PDF reports
  bool get canExportPdf => isAdmin;

  /// Can approve pending member registrations
  bool get canApprovePendingUsers => currentUser?.isKetua ?? false;

  /// Can view dashboard with all data
  bool get canViewFullDashboard => isAdmin;

  // === Navigation Visibility ===

  /// Show Anggota tab in navigation
  bool get showMembersTab => isAdmin;

  /// Show admin features in Iuran page
  bool get showIuranAdminFeatures => isAdmin;

  /// Show admin features in Arisan page
  bool get showArisanAdminFeatures => isAdmin;

  // === Helper Methods ===

  /// Get linked member ID for current user
  String? get linkedMemberId => currentUser?.linkedMemberId;

  /// Check if user has linked member data
  bool get hasLinkedMember => linkedMemberId != null;
}
