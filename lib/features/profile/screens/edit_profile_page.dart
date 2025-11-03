import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wislite/features/post/screens/map_selection_page.dart';
import 'package:wislite/common/utils/location_utils.dart';

class EditProfilePage extends StatefulWidget {
  final UserModel currentUser;
  const EditProfilePage({super.key, required this.currentUser});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _usernameController;
  late TextEditingController _descriptionController;
  late TextEditingController _locationNameController;
  GeoPoint? _locationGeoPoint;
  File? _avatarFile;
  final ImagePicker _picker = ImagePicker();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.currentUser.username);
    _descriptionController = TextEditingController(text: widget.currentUser.description ?? '');
    _locationNameController = TextEditingController(text: widget.currentUser.locationName ?? '');
    _locationGeoPoint = widget.currentUser.locationGeoPoint;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _descriptionController.dispose();
    _locationNameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final XFile? pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _avatarFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _pickLocation() async {
    // 1. Chuyển hướng đến trang map_selection_page.dart
    final LatLng? selectedLatLng = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MapSelectionPage()),
    );

    // 2. Kiểm tra nếu người dùng đã chọn vị trí và context còn tồn tại
    if (selectedLatLng == null || !mounted) return;

    // 3. Hiển thị loading (tái sử dụng cờ _isSaving)
    setState(() {
      _isSaving = true;
    });

    final newGeoPoint = GeoPoint(selectedLatLng.latitude, selectedLatLng.longitude);
    String newLocationName = "Không thể tìm thấy địa chỉ"; // Tên mặc định nếu lỗi

    try {
      // 4. Gọi LocationUtils để lấy tên địa chỉ (đây là lời gọi API)
      newLocationName = await LocationUtils.getAddressFromGeoPoint(newGeoPoint);
    } catch (e) {
      print("Lỗi _pickLocation (getAddress): $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: Không thể lấy tên địa chỉ. $e'), backgroundColor: Colors.red),
        );
      }
    }

    // 5. Cập nhật UI với cả GeoPoint VÀ Tên địa chỉ
    setState(() {
      _locationGeoPoint = newGeoPoint;
      _locationNameController.text = newLocationName;
      _isSaving = false; // Tắt loading
    });
  }

  void _saveProfile() async {
    if (_isSaving) return;
    setState(() { _isSaving = true; });

    // SỬA 2: Gọi đúng UserDataProvider
    final provider = Provider.of<UserDataProvider>(context, listen: false);

    try {
      await provider.updateProfile(
        widget.currentUser.uid,
        username: _usernameController.text.trim(),
        description: _descriptionController.text.trim(),
        avatarFile: _avatarFile,
        locationName: _locationNameController.text.trim(),
        locationGeoPoint: _locationGeoPoint,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cập nhật thất bại: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() { _isSaving = false; });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chỉnh sửa trang cá nhân'),
        actions: [
          // Hiển thị loading khi đang lưu
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white)),
            )
          else
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: _saveProfile,
            )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Avatar
            GestureDetector(
              onTap: _pickAvatar,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundImage: _avatarFile != null
                        ? FileImage(_avatarFile!)
                        : (widget.currentUser.avatarUrl != null && widget.currentUser.avatarUrl!.isNotEmpty)
                        ? NetworkImage(widget.currentUser.avatarUrl!)
                        : null as ImageProvider?,
                    child: (_avatarFile == null && (widget.currentUser.avatarUrl == null || widget.currentUser.avatarUrl!.isEmpty))
                        ? const Icon(Icons.person, size: 60)
                        : null,
                  ),
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: Colors.black.withOpacity(0.3),
                    child: const Icon(Icons.camera_alt, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Username
            TextField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Tên người dùng',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            // Mô tả
            TextField(
              controller: _descriptionController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Mô tả',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            Text('Vị trí (Tùy chọn)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            TextField(
              controller: _locationNameController,
              decoration: InputDecoration(
                labelText: 'Tên vị trí (ví dụ: "TP. Hồ Chí Minh")',
                border: const OutlineInputBorder(),
                // Nút chọn trên bản đồ
                suffixIcon: IconButton(
                  icon: const Icon(Icons.map_outlined),
                  onPressed: _pickLocation,
                  tooltip: 'Chọn trên bản đồ',
                ),
              ),
            ),
            // Hiển thị tọa độ nếu đã chọn
            if (_locationGeoPoint != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green[700], size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đã ghim tọa độ: (${_locationGeoPoint!.latitude.toStringAsFixed(4)}, ${_locationGeoPoint!.longitude.toStringAsFixed(4)})',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ),
                    // Nút xóa tọa độ
                    IconButton(
                      icon: const Icon(Icons.clear, size: 16),
                      onPressed: () {
                        setState(() {
                          _locationGeoPoint = null;
                        });
                      },
                      tooltip: 'Xóa tọa độ đã ghim',
                    )
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}