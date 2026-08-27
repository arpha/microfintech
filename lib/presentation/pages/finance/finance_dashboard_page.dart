import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';

class FinanceDashboardPage extends StatefulWidget {
  const FinanceDashboardPage({super.key});

  @override
  State<FinanceDashboardPage> createState() => _FinanceDashboardPageState();
}

class _FinanceDashboardPageState extends State<FinanceDashboardPage> {
  final _firestoreService = FirestoreService();
  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? _currentUser;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      String? tid = _tenantId;
      if (tid == null) {
        final prefs = await SharedPreferences.getInstance();
        tid = prefs.getString('selected_tenant_id');
      }
      
      if (uid != null && tid != null) {
        final user = await _firestoreService.getCurrentUser(tid, uid);
        if (mounted) setState(() => _currentUser = user);
      } else if (mounted) {
        // Safety fallback so UI is displayed even if currentUser object is incomplete
        setState(() {
          _currentUser = UserModel(
            id: uid ?? '',
            email: FirebaseAuth.instance.currentUser?.email ?? '',
            name: FirebaseAuth.instance.currentUser?.displayName ?? 'Pengguna',
            tenantId: tid ?? '',
            role: UserRole.anggota,
            status: UserStatus.active,
            createdAt: DateTime.now(),
          );
        });
      }
    } catch (e) {
      debugPrint('Error loading user in FinanceDashboardPage: $e');
    }
  }

  String formatK(double value) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    ).format(value);
  }

  Widget buildInfoCard(String label, String value, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: color.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: Stack(
          children: [
            // Subtle background pattern or gradient
            Positioned(
              right: -20,
              top: -20,
              child: Icon(
                icon,
                size: 80.sp,
                color: color.withOpacity(0.03),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(icon, color: color, size: 24.sp),
                  ),
                  const Spacer(),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 4.h),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUser == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final activeTenantId = _tenantId ?? _currentUser?.tenantId;
    if (activeTenantId == null || activeTenantId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dashboard Kas')),
        body: const Center(child: Text('Tenant ID tidak ditemukan')),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Dashboard Kas'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Premium Header Background
          Container(
            height: 280.h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.primaryColor.withOpacity(0.8),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(32.r),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -50.h,
                  right: -50.w,
                  child: Container(
                    width: 200.w,
                    height: 200.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30.h,
                  left: -30.w,
                  child: Container(
                    width: 120.w,
                    height: 120.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          StreamBuilder<List<MemberModel>>(
            stream: _firestoreService.getMembersStream(activeTenantId),
            builder: (context, memberSnapshot) {
              return StreamBuilder<List<UserModel>>(
                stream: _firestoreService.getUsersStream(activeTenantId),
                builder: (context, userSnapshot) {
                  // Identify Voluntary Members
                  final Set<String> voluntaryMemberIds = {};
                  if (memberSnapshot.hasData && userSnapshot.hasData) {
                    final userMap = {for (var u in userSnapshot.data!) u.id: u};
                    for (var m in memberSnapshot.data!) {
                      if (m.linkedUserId != null) {
                        final u = userMap[m.linkedUserId];
                        if (u != null && u.contributionType == UserContributionType.voluntary) {
                          voluntaryMemberIds.add(m.id);
                        }
                      }
                    }
                  }

                  return StreamBuilder<List<ContributionModel>>(
                    stream: _firestoreService.getContributionsStream(activeTenantId),
                    builder: (context, contribSnapshot) {
                      return StreamBuilder<List<TransactionModel>>(
                        stream: _firestoreService.getTransactionsStream(activeTenantId, limit: 1000),
                        builder: (context, txSnapshot) {
                          if (!memberSnapshot.hasData || !userSnapshot.hasData) {
                            return const Center(child: CircularProgressIndicator());
                          }

                          // CALCULATIONS (same as dashboard)
                          final now = DateTime.now();

                          // Amounts (Cash Flow)
                          double totalIuranMasukMonth = 0;
                          double totalPemasukanLainMonth = 0;
                          double totalPengeluaranMonth = 0;
                          
                          // Counts (Period)
                          int countSudahBayarMonth = 0;
                          int countBelumBayarMonth = 0;
                          int countVerifikasiMonth = 0;

                          // All Time Arrears
                          int countMenunggakAllTime = 0;
                          double totalTunggakanAllTime = 0;
                          double totalArrearsMonth = 0;

                          if (contribSnapshot.hasData) {
                            for (var c in contribSnapshot.data!) {
                              final isMandatory = !voluntaryMemberIds.contains(c.memberId);
                              
                              if (c.status == ContributionStatus.paid) {
                                final paidDate = c.paidAt ?? c.periodDate;
                                if (paidDate.year == now.year && paidDate.month == now.month) {
                                  totalIuranMasukMonth += c.totalAmount;
                                }
                              }

                              final isPeriodThisMonth = c.periodDate.year == now.year && c.periodDate.month == now.month;
                              
                              if (isPeriodThisMonth) {
                                if (c.status == ContributionStatus.paid) {
                                  countSudahBayarMonth++;
                                }

                                if (c.status != ContributionStatus.paid && c.status != ContributionStatus.submitted) {
                                  if (isMandatory) countBelumBayarMonth++;
                                } else if (c.status == ContributionStatus.submitted && isMandatory) {
                                  if (isMandatory) countBelumBayarMonth++;
                                }
                              }

                              if (isMandatory && c.status != ContributionStatus.paid) {
                                countMenunggakAllTime++;
                                totalTunggakanAllTime += c.totalAmount;
                              }
                              
                              if (c.status != ContributionStatus.paid && isMandatory) {
                                if (isPeriodThisMonth) {
                                  totalArrearsMonth += c.totalAmount;
                                }
                              }
                            }
                            
                            final totalBillable = countSudahBayarMonth + countBelumBayarMonth;
                            if (totalBillable > 0) {
                              countVerifikasiMonth = ((countSudahBayarMonth / totalBillable) * 100).round();
                            } else {
                              countVerifikasiMonth = 0;
                            }
                          }

                          if (txSnapshot.hasData) {
                            for (var tx in txSnapshot.data!) {
                              if (tx.createdAt.year == now.year && tx.createdAt.month == now.month) {
                                if (tx.type == TransactionType.deposit) {
                                  totalPemasukanLainMonth += tx.amount;
                                } else if (tx.type == TransactionType.expense) {
                                  totalPengeluaranMonth += tx.amount;
                                }
                              }
                            }
                          }
                          
                          double totalKasBulanIni = totalIuranMasukMonth + totalPemasukanLainMonth;

                          final int countTotalMandatoryMembers = (memberSnapshot.data ?? [])
                              .where((m) => !voluntaryMemberIds.contains(m.id))
                              .length;

                          double totalBalance = 0;
                          double virtualBalance = 0;
                          if (contribSnapshot.hasData) {
                            for (var c in contribSnapshot.data!) {
                              if (c.status == ContributionStatus.paid) {
                                if (c.paymentMethod == PaymentMethod.midtrans) {
                                  virtualBalance += c.totalAmount;
                                } else {
                                  totalBalance += c.totalAmount;
                                }
                              }
                            }
                          }
                          if (txSnapshot.hasData) {
                            for (var tx in txSnapshot.data!) {
                              if (tx.type == TransactionType.expense) {
                                if (tx.paymentMethod == PaymentMethod.midtrans) {
                                  virtualBalance -= tx.amount;
                                } else {
                                  totalBalance -= tx.amount;
                                }
                              } else if (tx.type == TransactionType.deposit) {
                                if (tx.paymentMethod == PaymentMethod.midtrans) {
                                  virtualBalance += tx.amount;
                                } else {
                                  totalBalance += tx.amount;
                                }
                              }
                            }
                          }

                          final currencyFormat = NumberFormat.currency(
                            locale: 'id_ID',
                            symbol: 'Rp ',
                            decimalDigits: 0,
                          );

                          final months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
                            'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

                          return ListView(
                            padding: EdgeInsets.fromLTRB(16.w, 100.h, 16.w, 16.w),
                            children: [
                               // Immersive Balance Cards
                               Column(
                                 children: [
                                   Container(
                                     width: double.infinity,
                                     padding: EdgeInsets.symmetric(vertical: 32.h, horizontal: 24.w),
                                     decoration: BoxDecoration(
                                       color: Colors.white,
                                       borderRadius: BorderRadius.circular(24.r),
                                       boxShadow: [
                                         BoxShadow(
                                           color: Colors.black.withOpacity(0.05),
                                           blurRadius: 20,
                                           offset: const Offset(0, 10),
                                         ),
                                       ],
                                     ),
                                     child: Column(
                                       crossAxisAlignment: CrossAxisAlignment.start,
                                       children: [
                                         Text(
                                           'Kas Grup (Cash)',
                                           style: TextStyle(
                                             color: Colors.grey[600],
                                             fontSize: 14.sp,
                                             fontWeight: FontWeight.w500,
                                           ),
                                         ),
                                         SizedBox(height: 12.h),
                                         Text(
                                           currencyFormat.format(totalBalance),
                                           style: TextStyle(
                                             color: Colors.black87,
                                             fontSize: 32.sp,
                                             fontWeight: FontWeight.bold,
                                           ),
                                         ),
                                       ],
                                     ),
                                   ),
                                   SizedBox(height: 16.h),
                                   Container(
                                     width: double.infinity,
                                     padding: EdgeInsets.symmetric(vertical: 32.h, horizontal: 24.w),
                                     decoration: BoxDecoration(
                                       color: Colors.white,
                                       borderRadius: BorderRadius.circular(24.r),
                                       boxShadow: [
                                         BoxShadow(
                                           color: Colors.blue.withOpacity(0.05),
                                           blurRadius: 20,
                                           offset: const Offset(0, 10),
                                         ),
                                       ],
                                       border: Border.all(color: Colors.blue.withOpacity(0.1)),
                                     ),
                                     child: Column(
                                       crossAxisAlignment: CrossAxisAlignment.start,
                                       children: [
                                         Row(
                                           mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                           children: [
                                             Text(
                                               'Kas Virtual',
                                               style: TextStyle(
                                                 color: Colors.blue[600],
                                                 fontSize: 14.sp,
                                                 fontWeight: FontWeight.bold,
                                               ),
                                             ),
                                             Icon(Icons.auto_awesome, color: Colors.blue, size: 16.sp),
                                           ],
                                         ),
                                         SizedBox(height: 12.h),
                                         Text(
                                           currencyFormat.format(virtualBalance),
                                           style: TextStyle(
                                             color: Colors.blue[800],
                                             fontSize: 32.sp,
                                             fontWeight: FontWeight.bold,
                                           ),
                                         ),
                                       ],
                                     ),
                                   ),
                                 ],
                               ),
                              
                              SizedBox(height: 8.h),
                              
                              Text(
                                'Statistik Keuangan Grup',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 12.h),
                              
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                childAspectRatio: 1.0,
                                mainAxisSpacing: 16.h,
                                crossAxisSpacing: 16.w,
                                children: [
                                  buildInfoCard('Total Kas Masuk (Bulan Ini)', formatK(totalKasBulanIni), Icons.account_balance_wallet_rounded, Colors.purple),
                                  buildInfoCard('Total Iuran Masuk (Bulan Ini)', formatK(totalIuranMasukMonth), Icons.assignment_turned_in_rounded, Colors.blue),
                                  buildInfoCard('Pemasukan Lain (Bulan Ini)', formatK(totalPemasukanLainMonth), Icons.savings_rounded, Colors.teal),
                                  buildInfoCard('Pengeluaran (Bulan Ini)', formatK(totalPengeluaranMonth), Icons.outbox_rounded, Colors.red),
                                ],
                              ),
                              SizedBox(height: 16.h),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  double itemWidth = (constraints.maxWidth - 16.w) / 2;
                                  double itemHeight = itemWidth / 1.0;
                                  
                                  return SizedBox(
                                    height: itemHeight,
                                    child: buildInfoCard('Total Anggota Wajib Iuran', '$countTotalMandatoryMembers org', Icons.people_alt_rounded, Colors.indigo),
                                  );
                                }
                              ),
                              SizedBox(height: 16.h),
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                padding: EdgeInsets.zero,
                                childAspectRatio: 1.0,
                                mainAxisSpacing: 16.h,
                                crossAxisSpacing: 16.w,
                                children: [
                                  buildInfoCard('Anggota Sudah Bayar (Bulan Ini)', '$countSudahBayarMonth org', Icons.check_circle_rounded, AppTheme.successColor),
                                  buildInfoCard('Anggota Belum Bayar (Bulan Ini)', '$countBelumBayarMonth org', Icons.cancel_rounded, Colors.orange),
                                  buildInfoCard('Persentase Lunas (Bulan Ini)', '$countVerifikasiMonth %', Icons.pie_chart_rounded, Colors.amber),
                                  buildInfoCard('Total Penunggak (Semua Waktu)', '$countMenunggakAllTime tagihan', Icons.warning_rounded, Colors.deepOrange),
                                  buildInfoCard('Nilai Tunggakan (Semua Waktu)', formatK(totalTunggakanAllTime), Icons.money_off_rounded, Colors.brown),
                                  buildInfoCard('Nilai Tunggakan (Bulan Ini)', formatK(totalArrearsMonth), Icons.money_off_rounded, Colors.redAccent),
                                ],
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
