import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final user = UserService.instance.currentUser;
    final roleService = user != null ? RoleService(user) : null;
    final tenantId = TenantService.instance.currentTenantId;

    return Drawer(
      child: Column(
        children: [
          // Header: User Profile
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              color: AppTheme.primaryColor,
            ),
            currentAccountPicture: (user?.photoUrl != null || FirebaseAuth.instance.currentUser?.photoURL != null)
                ? CustomNetworkImage(
                    imageUrl: user?.photoUrl ?? FirebaseAuth.instance.currentUser?.photoURL ?? '',
                    isCircle: true,
                  )
                : Container(
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        (user?.name.isNotEmpty == true ? user!.name[0] : (FirebaseAuth.instance.currentUser?.displayName?.isNotEmpty == true ? FirebaseAuth.instance.currentUser!.displayName![0] : '?')).toUpperCase(),
                        style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                      ),
                    ),
                  ),
            accountName: Text(
              user?.name ?? FirebaseAuth.instance.currentUser?.displayName ?? 'Pengguna',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp),
            ),
            accountEmail: Text(
              user?.email ?? '-',
              style: TextStyle(fontSize: 12.sp),
            ),
          ),

          // Menu Items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _DrawerItem(
                  icon: Icons.person_outline,
                  label: 'Profil Saya',
                  onTap: () {
                    Navigator.pop(context); // Close drawer
                    context.push('/profile');
                  },
                ),
                _DrawerItem(
                  icon: Icons.swap_horiz,
                  label: 'Ganti Paguyuban',
                  onTap: () {
                    Navigator.pop(context);
                    context.push('/tenant-selection');
                  },
                ),
                if (roleService?.isAdmin ?? false) ...[
                  const Divider(),
                  Padding(
                    padding: EdgeInsets.only(left: 16.w, top: 8.h, bottom: 8.h),
                    child: Text(
                      'Menu Admin',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6), 
                        fontSize: 12.sp, 
                        fontWeight: FontWeight.bold
                      ),
                    ),
                  ),
                  _DrawerItem(
                    icon: Icons.settings_outlined,
                    label: 'Pengaturan Paguyuban',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/tenant-settings');
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.campaign_outlined,
                    label: 'Broadcast / Pengumuman',
                    onTap: () {
                      Navigator.pop(context);
                      context.push('/broadcast');
                    },
                  ),
                ],
              ],
            ),
          ),
          
          const Divider(),
          _DrawerItem(
            icon: Icons.logout,
            label: 'Keluar (Logout)',
            iconColor: Colors.red,
            textColor: Colors.red,
            onTap: () async {
              Navigator.pop(context);
              await FirebaseAuth.instance.signOut();
              if (context.mounted) context.go('/login');
            },
          ),
          SizedBox(height: 16.h),
          Text(
            'Versi 1.0.0',
            style: TextStyle(color: Colors.grey[400], fontSize: 10.sp),
          ),
          SizedBox(height: 16.h),
        ],
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final Color? textColor;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    // Determine color based on theme or force light if we know background is dark
    // Assuming the app uses a dark theme overall based on screenshot
    final defaultColor = Theme.of(context).colorScheme.onSurface;

    return ListTile(
      leading: Icon(icon, color: iconColor ?? defaultColor.withValues(alpha: 0.7)),
      title: Text(
        label,
        style: TextStyle(
          color: textColor ?? defaultColor, // Use theme color (usually white in dark mode)
          fontSize: 14.sp,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
      dense: true,
      visualDensity: VisualDensity.compact,
    );
  }
}
