import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/admin/providers/admin_provider.dart';

class UserStatusDialog extends StatefulWidget {
  final UserModel user;
  const UserStatusDialog({super.key, required this.user});

  @override
  State<UserStatusDialog> createState() => _UserStatusDialogState();
}

class _UserStatusDialogState extends State<UserStatusDialog> {
  late UserStatus _selectedStatus;
  late TextEditingController _reasonController;
  late TextEditingController _suspensionDaysController;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.user.status;
    _reasonController = TextEditingController(text: widget.user.banReason);
    _suspensionDaysController = TextEditingController();

    // Nếu đang bị đình chỉ, hiển thị số ngày còn lại (nếu có)
    if (widget.user.status == UserStatus.suspended && widget.user.suspendedUntil != null) {
      final daysLeft = widget.user.suspendedUntil!.toDate().difference(DateTime.now()).inDays;
      if(daysLeft > 0) {
        _suspensionDaysController.text = daysLeft.toString();
      }
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _suspensionDaysController.dispose();
    super.dispose();
  }

  // Hàm xử lý khi nhấn nút Cập nhật
  Future<void> _handleUpdate() async {
    if (!_formKey.currentState!.validate()) {
      return; // Không hợp lệ
    }

    final reason = _reasonController.text.trim();
    final suspensionDays = int.tryParse(_suspensionDaysController.text.trim());

    // Gọi provider
    final provider = context.read<AdminProvider>();

    bool success = await provider.updateUserStatus(
      userId: widget.user.uid,
      newStatus: _selectedStatus,
      reason: reason,
      suspensionDays: suspensionDays,
    );

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cập nhật trạng thái thành công.'), backgroundColor: Colors.green),
      );
      Navigator.of(context).pop(); // Đóng dialog
    } else if (!success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: ${provider.error ?? 'Không thể cập nhật'}'), backgroundColor: Colors.red),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    // Lắng nghe trạng thái loading từ provider
    final isLoading = context.watch<AdminProvider>().isActionLoading;

    return AlertDialog(
      title: Text('Cập nhật: ${widget.user.username}'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Trạng thái hiện tại: ${_selectedStatus.name}", style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              // Dropdown chọn Status
              DropdownButtonFormField<UserStatus>(
                value: _selectedStatus,
                decoration: const InputDecoration(
                  labelText: 'Chọn trạng thái mới',
                  border: OutlineInputBorder(),
                ),
                items: UserStatus.values.map((status) {
                  return DropdownMenuItem(
                    value: status,
                    child: Text(status.name.toUpperCase()),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedStatus = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 16),
              // Trường nhập số ngày (chỉ hiện khi 'Suspended')
              if (_selectedStatus == UserStatus.suspended)
                TextFormField(
                  controller: _suspensionDaysController,
                  decoration: const InputDecoration(
                    labelText: 'Số ngày đình chỉ',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) {
                    if (_selectedStatus == UserStatus.suspended && (value == null || value.isEmpty || int.parse(value) <= 0)) {
                      return 'Phải lớn hơn 0';
                    }
                    return null;
                  },
                ),
              const SizedBox(height: 16),
              // Trường nhập lý do
              TextFormField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  labelText: 'Lý do cập nhật (Bắt buộc)',
                  hintText: 'VD: Cấm vì vi phạm nhiều lần...',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Lý do là bắt buộc';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: isLoading ? null : _handleUpdate,
          style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).highlightColor),
          child: isLoading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Lưu'),
        ),
      ],
    );
  }
}

