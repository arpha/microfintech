import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/poll_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:intl/intl.dart';

import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:microfintech/app_config.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:microfintech/services/export/export_helper.dart';
import 'package:microfintech/presentation/pages/poll/create_poll_dialog.dart';


class PollDetailPage extends StatefulWidget {
  final String pollId;
  const PollDetailPage({super.key, required this.pollId});

  @override
  State<PollDetailPage> createState() => _PollDetailPageState();
}

class _PollDetailPageState extends State<PollDetailPage> {
  final _firestoreService = FirestoreService();
  int? _selectedOption;
  bool _isVoting = false;
  bool _hasVoted = false;
  int? _myVote;

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;
  bool get _isKetua => _currentUser?.isKetua ?? false;

  @override
  void initState() {
    super.initState();
    _checkVoteStatus();
  }

  Future<void> _checkVoteStatus() async {
    if (_tenantId == null || _currentUser?.linkedMemberId == null) return;
    
    final hasVoted = await _firestoreService.hasUserVoted(
      _tenantId!,
      widget.pollId,
      _currentUser!.linkedMemberId!,
    );
    
    if (hasVoted && mounted) {
      // Get the user's vote
      final votes = await _firestoreService.getPollVotesStream(_tenantId!, widget.pollId).first;
      final myVote = votes.where((v) => v.memberId == _currentUser!.linkedMemberId).firstOrNull;
      
      setState(() {
        _hasVoted = true;
        _myVote = myVote?.selectedOption;
      });
    }
  }

  Future<void> _submitVote() async {
    if (_selectedOption == null || _tenantId == null || _currentUser?.linkedMemberId == null) return;

    setState(() => _isVoting = true);

    try {
      final vote = PollVote(
        id: _currentUser!.linkedMemberId!,
        pollId: widget.pollId,
        memberId: _currentUser!.linkedMemberId!,
        memberName: _currentUser!.name,
        selectedOption: _selectedOption!,
        votedAt: DateTime.now(),
      );

      await _firestoreService.submitVote(_tenantId!, widget.pollId, vote);

      if (mounted) {
        setState(() {
          _hasVoted = true;
          _myVote = _selectedOption;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vote berhasil!'),
            backgroundColor: Colors.green,
          ),
        );
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal vote: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isVoting = false);
    }
  }

  Future<void> _closePoll() async {
    if (_tenantId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          elevation: 0,
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_clock_rounded, size: 48.sp, color: Colors.orange),
                ),
                SizedBox(height: 20.h),
                Text(
                  'Tutup Polling?',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  'Polling yang sudah ditutup tidak dapat dibuka kembali. Pastikan semua partisipan sudah memberikan suara.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: isDark ? Colors.white70 : Colors.grey[600],
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 24.h),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
                          ),
                        ),
                        child: Text(
                          'Batal',
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                        ),
                        child: const Text('Tutup Polling', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirm == true) {
      await _firestoreService.closePoll(_tenantId!, widget.pollId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Polling berhasil ditutup')),
        );
      }
    }
  }

  void _sharePoll(PollModel poll, List<PollVote> votes) {
    final totalVotes = votes.length;
    final voteCounts = <int, int>{};
    for (var vote in votes) {
      voteCounts[vote.selectedOption] = (voteCounts[vote.selectedOption] ?? 0) + 1;
    }

    String message = '📊 *POLLING: ${poll.title}*\n';
    if (poll.description != null && poll.description!.isNotEmpty) {
      message += '${poll.description}\n';
    }
    message += '\n';

    for (int i = 0; i < poll.options.length; i++) {
        final count = voteCounts[i] ?? 0;
        final percent = totalVotes > 0 ? (count / totalVotes * 100).toStringAsFixed(1) : '0';
        message += '${i + 1}. ${poll.options[i]} ($count suara - $percent%)\n';
    }

    message += '\n👥 *Total: $totalVotes Suara*\n';
    message += '⏰ Batas: ${DateFormat('dd MMM yyyy, HH:mm').format(poll.deadline)}\n\n';
    message += 'Ayo ikut berikan suara Anda di aplikasi *SiGuyub*!\n';
    
    final domain = AppConfig.instance.isProd 
        ? 'microfintech-prod.web.app' 
        : 'microfintech-paguyuban.web.app';

    message += '\nKlik link berikut untuk ikut memberikan suara:\nhttps://$domain/polls/${poll.id}';

    Share.share(message);
  }

  void _showAllVoters(List<PollVote> votes, List<String> options) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          builder: (_, controller) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 20,
                  ),
                ],
              ),
              child: Column(
                children: [
                  SizedBox(height: 16.h),
                  Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Daftar Partisipan',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Total: ${votes.length} Suara',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey[200]),
                  Expanded(
                    child: ListView.separated(
                      controller: controller,
                      padding: EdgeInsets.all(20.w),
                      itemCount: votes.length,
                      separatorBuilder: (c, i) => Divider(
                        height: 1,
                        indent: 60.w,
                        color: isDark ? Colors.white10 : Colors.grey[100],
                      ),
                      itemBuilder: (context, index) {
                        final vote = votes[index];
                        return ListTile(
                          contentPadding: EdgeInsets.symmetric(vertical: 4.h),
                          leading: CircleAvatar(
                            radius: 20.r,
                            backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                            child: Text(
                              vote.memberName.isNotEmpty ? vote.memberName[0].toUpperCase() : '?',
                              style: TextStyle(
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 16.sp,
                              ),
                            ),
                          ),
                          title: Text(
                            vote.memberName,
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp),
                          ),
                          subtitle: Text(
                            options[vote.selectedOption],
                            style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                          ),
                          trailing: Text(
                            DateFormat('dd/MM HH:mm').format(vote.votedAt),
                            style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _exportToExcel(PollModel poll, List<PollVote> votes) async {
    try {
      final excel = Excel.createExcel();
      const sheetName = 'Hasil Polling';
      excel.rename('Sheet1', sheetName);
      final sheet = excel[sheetName];

      final headerStyle = CellStyle(
        bold: true,
        fontColorHex: ExcelColor.white,
        backgroundColorHex: ExcelColor.blueGrey800,
        horizontalAlign: HorizontalAlign.Center,
      );

      final greenHeader = CellStyle(
        bold: true,
        fontColorHex: ExcelColor.white,
        backgroundColorHex: ExcelColor.green800,
        horizontalAlign: HorizontalAlign.Center,
      );

      // Title & Overview
      sheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(poll.title);
      sheet.cell(CellIndex.indexByString('A1')).cellStyle = CellStyle(bold: true, fontSize: 16);

      sheet.cell(CellIndex.indexByString('A2')).value = TextCellValue(
        'Dibuat oleh: ${poll.creatorName} | Dibuat Tgl: ${DateFormat('dd/MM/yyyy HH:mm').format(poll.createdAt)}'
      );
      sheet.cell(CellIndex.indexByString('A3')).value = TextCellValue(
        'Batas Waktu: ${DateFormat('dd/MM/yyyy HH:mm').format(poll.deadline)} | Total Suara: ${votes.length}'
      );

      if (poll.description != null && poll.description!.isNotEmpty) {
        sheet.cell(CellIndex.indexByString('A4')).value = TextCellValue('Deskripsi: ${poll.description}');
      }

      // Summary Table Header
      int startRow = 6;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: startRow)).value = TextCellValue('No');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: startRow)).value = TextCellValue('Opsi Pilihan');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: startRow)).value = TextCellValue('Jumlah Suara');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: startRow)).value = TextCellValue('Persentase');

      for (int i = 0; i < 4; i++) {
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: startRow)).cellStyle = headerStyle;
      }

      // Summary Data
      for (int i = 0; i < poll.options.length; i++) {
        final optionStr = poll.options[i];
        final count = votes.where((v) => v.selectedOption == i).length;
        final percentage = votes.isEmpty ? 0.0 : (count / votes.length) * 100;
        final row = startRow + 1 + i;

        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = IntCellValue(i + 1);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = TextCellValue(optionStr);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = IntCellValue(count);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = TextCellValue('${percentage.toStringAsFixed(1)}%');
      }

      // Detail Voters Header
      final voterHeaderRow = startRow + poll.options.length + 3;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: voterHeaderRow)).value = TextCellValue('DAFTAR PEMILIH');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: voterHeaderRow)).cellStyle = CellStyle(bold: true, fontSize: 14);

      final voterTableHead = voterHeaderRow + 1;
      final voterHeaders = ['No', 'Nama Pemilih', 'Pilihan', 'Waktu Memilih'];
      for (int i = 0; i < voterHeaders.length; i++) {
        final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: voterTableHead));
        cell.value = TextCellValue(voterHeaders[i]);
        cell.cellStyle = greenHeader;
      }

      // Detail Voters Data
      for (int i = 0; i < votes.length; i++) {
        final vote = votes[i];
        final optionName = vote.selectedOption >= 0 && vote.selectedOption < poll.options.length
            ? poll.options[vote.selectedOption]
            : 'Opsi #${vote.selectedOption + 1}';
        final row = voterTableHead + 1 + i;

        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = IntCellValue(i + 1);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = TextCellValue(vote.memberName);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = TextCellValue(optionName);
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = TextCellValue(DateFormat('dd/MM/yyyy HH:mm').format(vote.votedAt));
      }

      // Save & Launch File
      final safeTitle = poll.title.replaceAll(RegExp(r'[^\w\s-]'), '').replaceAll(' ', '_');
      final fileName = 'Hasil_Polling_${safeTitle}.xlsx';
      final fileBytes = excel.save();

      if (fileBytes != null) {
        await saveAndLaunchFile(fileBytes, fileName);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengeksport data Excel: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppTheme.primaryColor;
    final topPadding = MediaQuery.of(context).padding.top + kToolbarHeight + 10.h;

    return StreamBuilder<PollModel?>(
      stream: _firestoreService.getPollsStream(_tenantId!).map(
        (polls) => polls.where((p) => p.id == widget.pollId).firstOrNull,
      ),
      builder: (context, pollSnapshot) {
        if (pollSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final poll = pollSnapshot.data;
        if (poll == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Polling')),
            body: const Center(child: Text('Polling tidak ditemukan')),
          );
        }

        return Scaffold(
          backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: const Text('Detail Polling'),
            backgroundColor: Colors.transparent,
            elevation: 0,
            foregroundColor: Colors.white,
            centerTitle: true,
            scrolledUnderElevation: 0,
            actions: [
              if (_isKetua) ...[
                Container(
                  margin: EdgeInsets.only(right: 4.w),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.edit_rounded, size: 20),
                    onPressed: () => CreatePollDialog.show(context, poll: poll),
                    tooltip: 'Edit Polling',
                  ),
                ),
                if (poll.canVote)
                  Container(
                    margin: EdgeInsets.only(right: 8.w),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.lock_rounded, size: 20),
                      onPressed: _closePoll,
                      tooltip: 'Tutup Polling',
                    ),
                  ),
              ],
            ],
          ),
          body: Stack(
            children: [
              // Premium Header Background
              Container(
                height: 280.h,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      primaryColor,
                      primaryColor.withOpacity(0.8),
                      AppTheme.secondaryColor.withOpacity(0.6),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(32.r),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: -60.h,
                      left: -40.w,
                      child: Container(
                        width: 180.w,
                        height: 180.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 40.h,
                      right: -20.w,
                      child: Container(
                        width: 140.w,
                        height: 140.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.05),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              StreamBuilder<List<PollVote>>(
                stream: _firestoreService.getPollVotesStream(_tenantId!, widget.pollId),
                builder: (context, votesSnapshot) {
                  final votes = votesSnapshot.data ?? [];
                  final totalVotes = votes.length;

                  // Count votes per option
                  final voteCounts = <int, int>{};
                  for (var vote in votes) {
                    voteCounts[vote.selectedOption] = (voteCounts[vote.selectedOption] ?? 0) + 1;
                  }

                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20.w, topPadding, 20.w, 20.h),
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        // Poll Info Card
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(24.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(isDark ? 0.3 : 0.08),
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          padding: EdgeInsets.all(24.w),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      poll.title,
                                      style: TextStyle(
                                        fontSize: 22.sp,
                                        fontWeight: FontWeight.bold,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                  if (!poll.canVote)
                                    Container(
                                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                                      decoration: BoxDecoration(
                                        color: Colors.red.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(20.r),
                                      ),
                                      child: Text(
                                        'Berakhir',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.red,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (poll.description != null && poll.description!.isNotEmpty) ...[
                                SizedBox(height: 12.h),
                                Text(
                                  poll.description!,
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    color: isDark ? Colors.white70 : Colors.grey[600],
                                    height: 1.5,
                                  ),
                                ),
                              ],
                              SizedBox(height: 20.h),
                              Divider(color: isDark ? Colors.white10 : Colors.grey[100], height: 1),
                              SizedBox(height: 16.h),
                              
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildInfoBadge(
                                    Icons.person_rounded,
                                    poll.creatorName.split(' ')[0], 
                                    isDark ? Colors.blue.shade300 : Colors.blue.shade700,
                                    isDark ? Colors.blue.shade900.withOpacity(0.3) : Colors.blue.shade50,
                                  ),
                                  _buildInfoBadge(
                                    Icons.calendar_today_rounded,
                                    DateFormat('dd MMM, HH:mm').format(poll.deadline),
                                    poll.canVote 
                                      ? (isDark ? Colors.green.shade300 : Colors.green.shade700)
                                      : (isDark ? Colors.red.shade300 : Colors.red.shade700),
                                    poll.canVote
                                      ? (isDark ? Colors.green.shade900.withOpacity(0.3) : Colors.green.shade50)
                                      : (isDark ? Colors.red.shade900.withOpacity(0.3) : Colors.red.shade50),
                                  ),
                                  _buildInfoBadge(
                                    Icons.how_to_vote_rounded,
                                    '$totalVotes Suara',
                                    isDark ? Colors.orange.shade300 : Colors.orange.shade700,
                                    isDark ? Colors.orange.shade900.withOpacity(0.3) : Colors.orange.shade50,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        
                        SizedBox(height: 24.h),

                        // Actions Row (Share/Export)
                        SizedBox(
                          height: 50.h,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              _buildActionChip(
                                icon: Icons.share_rounded,
                                label: 'Bagikan WA',
                                onTap: () => _sharePoll(poll, votes),
                                color: Colors.green,
                                isDark: isDark,
                              ),
                              if (_isKetua) ...[
                                SizedBox(width: 12.w),
                                _buildActionChip(
                                  icon: Icons.download_rounded,
                                  label: 'Export Excel',
                                  onTap: () => _exportToExcel(poll, votes),
                                  color: Colors.blue,
                                  isDark: isDark,
                                ),
                              ],
                            ],
                          ),
                        ),

                        SizedBox(height: 24.h),

                        // Options List
                        Row(
                          children: [
                            Container(
                              width: 4.w,
                              height: 24.h,
                              decoration: BoxDecoration(
                                color: primaryColor,
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Text(
                              _hasVoted || !poll.canVote ? 'Hasil Voting' : 'Pilih Jawaban',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 16.h),
                        
                        ...List.generate(poll.options.length, (index) {
                          final option = poll.options[index];
                          final count = voteCounts[index] ?? 0;
                          final percentage = totalVotes > 0 ? (count / totalVotes * 100) : 0.0;
                          final isMyVote = _myVote == index;

                          if (_hasVoted || !poll.canVote) {
                            return _buildResultOption(option, count, percentage, isMyVote, index, isDark);
                          } else {
                            return _buildSelectableOption(option, index, isDark);
                          }
                        }),

                        SizedBox(height: 24.h),

                        // Vote Button
                        if (!_hasVoted && poll.canVote && _currentUser?.linkedMemberId != null)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _selectedOption != null && !_isVoting ? _submitVote : null,
                              style: ElevatedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 16.h),
                                backgroundColor: primaryColor,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                                elevation: 8,
                                shadowColor: primaryColor.withOpacity(0.4),
                              ),
                              child: _isVoting
                                  ? SizedBox(
                                      width: 24.w,
                                      height: 24.w,
                                      child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                    )
                                  : Text(
                                      'Kirim Voting',
                                      style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                                    ),
                            ),
                          ),

                        // Native Ad
                        const NativeAdWidget(margin: EdgeInsets.symmetric(vertical: 24)),
                        
                        // Voter List section
                        if (votes.isNotEmpty) ...[
                          Row(
                            children: [
                              Container(
                                width: 4.w,
                                height: 24.h,
                                decoration: BoxDecoration(
                                  color: AppTheme.secondaryColor,
                                  borderRadius: BorderRadius.circular(4.r),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Text(
                                'Daftar Partisipan',
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white10 : Colors.grey[200],
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Text(
                                  '$totalVotes Orang',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white70 : Colors.grey[700],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 16.h),
                          Container(
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                              borderRadius: BorderRadius.circular(20.r),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: EdgeInsets.zero,
                              itemCount: votes.length > 5 ? 5 : votes.length, // Show top 5
                              separatorBuilder: (c, i) => Divider(
                                height: 1, 
                                indent: 60.w, 
                                color: isDark ? Colors.white10 : Colors.grey[100]
                              ),
                              itemBuilder: (context, index) {
                                final vote = votes[index];
                                return ListTile(
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
                                  leading: CircleAvatar(
                                    radius: 20.r,
                                    backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                                    child: Text(
                                      vote.memberName.isNotEmpty ? vote.memberName[0].toUpperCase() : '?',
                                      style: TextStyle(
                                        color: AppTheme.primaryColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16.sp,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    vote.memberName,
                                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.sp),
                                  ),
                                  subtitle: Text(
                                    poll.options[vote.selectedOption],
                                    style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Text(
                                    DateFormat('dd/MM HH:mm').format(vote.votedAt),
                                    style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                                  ),
                                );
                              },
                            ),
                          ),
                          if (votes.length > 5)
                            Padding(
                              padding: EdgeInsets.only(top: 12.h),
                              child: Center(
                                child: TextButton(
                                  onPressed: () {
                                    _showAllVoters(votes, poll.options);
                                  },
                                  child: Text('Lihat Semua (${votes.length})'),
                                ),
                              ),
                            ),
                        ],
                        SizedBox(height: 40.h),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoBadge(IconData icon, String text, Color color, Color bgColor) {
    return Expanded(
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 4.w),
        padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 8.w),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20.sp, color: color),
            SizedBox(height: 4.h),
            Text(
              text,
              style: TextStyle(
                fontSize: 11.sp, 
                fontWeight: FontWeight.bold,
                color: color,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionChip({
    required IconData icon, 
    required String label, 
    required VoidCallback onTap, 
    required Color color,
    required bool isDark,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: color.withOpacity(0.3)),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18.sp, color: color),
              SizedBox(width: 8.w),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectableOption(String option, int index, bool isDark) {
    final isSelected = _selectedOption == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedOption = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: EdgeInsets.only(bottom: 12.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: isSelected 
              ? AppTheme.primaryColor.withOpacity(0.1) 
              : (isDark ? const Color(0xFF1E293B) : Colors.white),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white10 : Colors.grey.shade200),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            if (!isSelected)
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 24.w,
              height: 24.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? AppTheme.primaryColor : Colors.grey.shade400,
                  width: 2,
                ),
                color: isSelected ? AppTheme.primaryColor : Colors.transparent,
              ),
              child: isSelected 
                  ? Icon(Icons.check, size: 16.sp, color: Colors.white) 
                  : null,
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Text(
                option,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected 
                      ? AppTheme.primaryColor 
                      : (isDark ? Colors.white : Colors.black87),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultOption(String option, int count, double percentage, bool isMyVote, int index, bool isDark) {
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  option,
                  style: TextStyle(
                    fontSize: 15.sp, 
                    fontWeight: isMyVote ? FontWeight.bold : FontWeight.w500,
                    color: isMyVote ? AppTheme.primaryColor : (isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ),
              if (isMyVote)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    'Pilihan Anda',
                    style: TextStyle(fontSize: 10.sp, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8.h),
          Stack(
            children: [
              Container(
                height: 30.h,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              FractionallySizedBox(
                widthFactor: percentage / 100,
                child: Container(
                  height: 30.h,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isMyVote 
                          ? [AppTheme.primaryColor.withOpacity(0.7), AppTheme.primaryColor]
                          : [Colors.grey.shade400, Colors.grey.shade600],
                    ),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
              ),
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${percentage.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          color: percentage > 50 ? Colors.white : (isDark ? Colors.white70 : Colors.black54),
                        ),
                      ),
                      Text(
                        '$count Suara',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: percentage > 50 ? Colors.white : (isDark ? Colors.white70 : Colors.black54),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
