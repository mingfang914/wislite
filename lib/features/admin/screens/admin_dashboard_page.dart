import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/report_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/admin/providers/admin_provider.dart';
import 'package:wislite/features/admin/screens/report_detail_page.dart';
import 'package:wislite/features/admin/widgets/user_management_tab.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final userProvider = context.watch<UserDataProvider>();
    final currentUserModel = userProvider.currentUserModel;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bảng điều khiển Admin'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.report_problem), text: 'Báo cáo'),
              Tab(icon: Icon(Icons.manage_accounts), text: 'Người dùng'),
            ],
          ),
        ),
        body: Center(
          child: _buildBody(context, currentUserModel),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, UserModel? userModel) {
    if (userModel == null) {
      return const CircularProgressIndicator();
    }

    if (userModel.role != UserRole.admin) {
      return const Text(
        'Bạn không có quyền truy cập.',
        style: TextStyle(fontSize: 16, color: Colors.red),
      );
    }

    return ChangeNotifierProvider(
      create: (context) {
        final provider = AdminProvider();
        provider.startListeners();
        return provider;
      },
      child: const TabBarView(
        children: [
          _ReportsTab(),
          UserManagementTab(),
        ],
      ),
    );
  }
}

class _ReportsTab extends StatelessWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<AdminProvider>(
      builder: (context, provider, child) {
        if (provider.isLoadingReports && provider.pendingReports.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.pendingReports.isEmpty) {
          return const Center(
            child: Text(
              'Tuyệt vời! Không có báo cáo nào chờ xử lý.',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        return ListView.builder(
          itemCount: provider.pendingReports.length,
          itemBuilder: (context, index) {
            final report = provider.pendingReports[index];
            return _ReportCard(report: report, provider: provider);
          },
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  final ReportModel report;
  final AdminProvider provider;

  const _ReportCard({
    required this.report,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      elevation: 2,
      child: ListTile(
        leading: const Icon(Icons.report_problem, color: Colors.orange, size: 32),
        title: Text(
          'Báo cáo bài viết của: ${report.offenderInfo.username}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Lý do: ${report.reason}'),
            Text(
              'Bởi: ${report.reporterInfo.username} • ${TimeUtils.getTimeAgo(report.createdAt)}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChangeNotifierProvider.value(
                value: provider,
                child: ReportDetailPage(report: report),
              ),
            ),
          );
        },
      ),
    );
  }
}
