import 'package:microfintech/data/models/user_model.dart';

/// Service to check role-based permissions
class RoleService {
  final UserModel? currentUser;

  RoleService(this.currentUser);

  // Check if user is admin (ketua or bendahara)
  bool get isAdmin => currentUser?.isAdmin ?? false;

  // Check if user is regular member
  bool get isMember => currentUser?.isMember ?? false;

  // Check if user is ketua
  bool get isKetua => currentUser?.isKetua ?? false;

  // Check if user is superadmin
  bool get isSuperAdmin => currentUser?.role == UserRole.superadmin;

  // Check if user is bendahara
  bool get isBendahara => currentUser?.isBendahara ?? false;

  // Check if user is pending approval
  bool get isPending => currentUser?.isPending ?? false;

  /// Check if user can manage financial tasks (Bendahara only, not Ketua)
  bool get canManageFinances => (isAdmin || isSuperAdmin) && !isKetua;

  // === Feature Permissions ===

  /// Can view all members list
  bool get canViewAllMembers => isAdmin || isSuperAdmin || isMember;

  /// Can add new members (Ketua or Superadmin)
  bool get canAddMembers => isKetua || isSuperAdmin;

  /// Can edit existing members (Admin = Ketua + Bendahara)
  bool get canEditMembers => isAdmin || isSuperAdmin;

  /// Can delete members (Ketua or Superadmin)
  bool get canDeleteMembers => isKetua || isSuperAdmin;

  /// Can generate monthly contributions
  bool get canGenerateContributions => isBendahara || isSuperAdmin;

  /// Can confirm payment for any member
  bool get canConfirmPayments => isBendahara || isSuperAdmin;

  /// Can view all contributions (not just own)
  bool get canViewAllContributions => isBendahara || isSuperAdmin;

  /// Can create arisan and manage rounds
  bool get canManageArisan => isBendahara || isSuperAdmin;

  /// Can perform arisan draw
  bool get canDrawArisan => isBendahara || isSuperAdmin;

  /// Can view all transactions
  bool get canViewAllTransactions => isBendahara || isSuperAdmin;

  /// Can export PDF reports
  bool get canExportPdf => isBendahara || isSuperAdmin;

  /// Can approve pending member registrations
  bool get canApprovePendingUsers => isKetua || isSuperAdmin;

  /// Can view dashboard with all data
  bool get canViewFullDashboard => isAdmin;

  // === Navigation Visibility ===

  /// Show Anggota tab in navigation
  bool get showMembersTab => isAdmin || isMember;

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
