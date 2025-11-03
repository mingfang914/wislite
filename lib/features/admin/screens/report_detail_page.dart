import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/report_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/admin/providers/admin_provider.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/common/utils/time_utils.dart';

class ReportDetailPage extends StatefulWidget {
  final ReportModel report;
  const ReportDetailPage({super.key, required this.report});

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  final _notesController = TextEditingController();

  // Hàm cho các hành động cụ thể
  Future<void> _onDismiss(BuildContext context) async {
    // Lấy provider (read: không cần build lại)
    final provider = context.read<AdminProvider>();
    final notes = _notesController.text.trim().isEmpty
        ? "Bỏ qua báo cáo (không có ghi chú)"
        : _notesController.text.trim();

    final success = await provider.dismissReport(
      widget.report.reportId,
      notes,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Đã bỏ qua báo cáo."),
            backgroundColor: Colors.green),
      );
      Navigator.of(context).pop();
    }
  }

  void _onWarn(BuildContext context) async {
    final provider = context.read<AdminProvider>();
    final notes = _notesController.text.trim();

    if (notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vui lòng nhập lý do cảnh cáo vào Ghi chú.'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    final success = await provider.sendWarning(
      widget.report.offenderInfo.userId,
      notes, // Dùng ghi chú làm lý do
      reportId: widget.report.reportId,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Đã gửi cảnh cáo cho người dùng."),
            backgroundColor: Colors.green),
      );
      Navigator.of(context).pop();
    }
  }

  void _onBan(BuildContext context) async {
    final provider = context.read<AdminProvider>();
    final notes = _notesController.text.trim();

    if (notes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Vui lòng nhập lý do cấm tài khoản vào Ghi chú.'),
            backgroundColor: Colors.red),
      );
      return;
    }

    final success = await provider.updateUserStatus(
      userId: widget.report.offenderInfo.userId,
      newStatus: UserStatus.banned,
      reason: notes,
      reportIdToResolve: widget.report.reportId,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Đã cấm tài khoản vĩnh viễn."),
            backgroundColor: Colors.green),
      );
      Navigator.of(context).pop();
    }
  }

  // ---------------------------------------------------

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Lấy thông tin chi tiết của người vi phạm từ UserDataProvider
    final offender =
    context.watch<UserDataProvider>().getUser(widget.report.offenderInfo.userId);
    // Tải thông tin nếu chưa có
    if (offender == null) {
      context
          .read<UserDataProvider>()
          .fetchUserIfNeeded(widget.report.offenderInfo.userId);
    }

    final isProcessing = context.watch<AdminProvider>().isActionLoading;
    // Lấy lỗi (nếu có) từ provider
    final error = context.watch<AdminProvider>().error;

    // Hiển thị lỗi nếu có
    if (error != null && !isProcessing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error), backgroundColor: Colors.red));
      });
    }
    // ----------------------------------------------

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết Báo cáo'),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoSection("Người báo cáo:", [
                  Text('Tên: ${widget.report.reporterInfo.username}'),
                  Text('ID: ${widget.report.reporterInfo.userId}'),
                ]),
                _buildInfoSection("Người vi phạm:", [
                  Text('Tên: ${widget.report.offenderInfo.username}'),
                  Text('ID: ${widget.report.offenderInfo.userId}'),
                  // Hiển thị số lần vi phạm nếu đã tải
                  if (offender != null)
                    Text(
                        'Số lần vi phạm trước: ${offender.violationCount}',
                        style: const TextStyle(
                            color: Colors.red, fontWeight: FontWeight.bold)),
                ]),
                _buildInfoSection("Nội dung Báo cáo:", [
                  Text('Lý do: ${widget.report.reason}',
                      style: const TextStyle(fontStyle: FontStyle.italic)),
                  Text(
                      'Thời gian: ${TimeUtils.formatMessageTimestamp(widget.report.createdAt)}'),
                ]),
                _buildInfoSection("Bài viết vi phạm:", [
                  Text(
                      'Nội dung: "${widget.report.postInfo.contentSnapshot}"',
                      style: const TextStyle(fontSize: 16)),
                  if (widget.report.postInfo.imageUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Image.network(widget.report.postInfo.imageUrl!),
                    ),
                  Text('Post ID: ${widget.report.postInfo.postId}',
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ]),

                const Divider(height: 32),

                // Vùng hành động của Admin
                Text('Ghi chú của Admin (Lý do xử lý):',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                TextField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'VD: Gửi cảnh cáo vì ngôn từ không phù hợp...',
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),

                Text('Hành động:', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Nút Bỏ qua
                    ElevatedButton.icon(
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Bỏ qua'),
                      style:
                      ElevatedButton.styleFrom(backgroundColor: Colors.green[300]),
                      onPressed: isProcessing ? null : () => _onDismiss(context),
                    ),
                    // Nút Cảnh cáo
                    ElevatedButton.icon(
                      icon: const Icon(Icons.warning_amber_outlined),
                      label: const Text('Cảnh cáo'),
                      style:
                      ElevatedButton.styleFrom(backgroundColor: Colors.orange[200]),
                      onPressed: isProcessing ? null : () => _onWarn(context),
                    ),
                    // Nút Cấm
                    ElevatedButton.icon(
                      icon: const Icon(Icons.gavel_outlined),
                      label: const Text('Cấm'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red[300]),
                      onPressed: isProcessing ? null : () => _onBan(context),
                    ),
                  ],
                ),
                const SizedBox(height: 80), // Thêm khoảng trống
              ],
            ),
          ),
          // Lớp phủ loading
          if (isProcessing)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Đang xử lý...',
                        style: TextStyle(color: Colors.white, fontSize: 16)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12.0),
      margin: const EdgeInsets.only(bottom: 12.0),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const Divider(height: 12),
          ...children,
        ],
      ),
    );
  }
}

