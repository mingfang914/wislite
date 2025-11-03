import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:wislite/features/home/services/post_service.dart';
import 'package:wislite/features/post/screens/map_selection_page.dart';
import 'package:wislite/features/post/widgets/user_info_header.dart';

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  final PostService _postService = PostService();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _hashtagController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  File? _imageFile;
  LatLng? _selectedLocation;
  String _selectedLocationName = '';
  bool _isLoading = false;
  String _selectedStatus = 'public';

  @override
  void dispose() {
    _contentController.dispose();
    _hashtagController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _pickLocation() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const MapSelectionPage()),
    );
    if (result != null && result is LatLng) {
      setState(() {
        _selectedLocation = result;
        _selectedLocationName =
        'Tại: ${result.latitude.toStringAsFixed(4)}, ${result.longitude.toStringAsFixed(4)}';
      });
    }
  }

  Future<void> _submitPost() async {
    if (_contentController.text.trim().isEmpty && _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập nội dung hoặc chọn một ảnh.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    GeoPoint? postLocation;
    if (_selectedLocation != null) {
      postLocation =
          GeoPoint(_selectedLocation!.latitude, _selectedLocation!.longitude);
    }

    try {
      await _postService.addPost(
        content: _contentController.text.trim(),
        hashtagInput: _hashtagController.text.trim(),
        imageFile: _imageFile,
        location: postLocation,
        status: _selectedStatus,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Đăng bài thành công!'),
              backgroundColor: Colors.green),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Đăng bài thất bại: ${e.toString()}'),
              backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // --- Giao diện ---
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: theme.dividerColor),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tạo bài viết'),
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.textTheme.bodyLarge?.color,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: TextButton(
              onPressed: _isLoading ? null : _submitPost,
              child: _isLoading
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
                  : Text(
                'Đăng',
                style: TextStyle(
                    color: theme.primaryColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ✅ SỬA LỖI RenderFlex: Bọc bằng Expanded
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: const UserInfoHeader(), // Avatar + tên user
                  ),
                ),
                _buildStatusDropdown(), // Dropdown công khai/riêng tư
              ],
            ),
            const SizedBox(height: 20),

            // Ô nhập nội dung
            TextField(
              controller: _contentController,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                hintText: 'Bạn đang nghĩ gì?',
                border: InputBorder.none,
                hintStyle: TextStyle(fontSize: 18),
              ),
              style: const TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 16),

            // Hiển thị ảnh (nếu có)
            if (_imageFile != null) _buildImagePreview(),
            const SizedBox(height: 16),

            // Ô nhập hashtag
            TextField(
              controller: _hashtagController,
              decoration: InputDecoration(
                hintText: 'hashtag (vd: #wislite #cartoon)',
                prefixIcon: Icon(Icons.tag, color: Colors.grey[600]),
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: inputBorder,
              ),
            ),
            const SizedBox(height: 8),

            // Hiển thị vị trí
            if (_selectedLocationName.isNotEmpty) _buildLocationChip(),

            const Divider(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(
                    Icons.photo_library, 'Ảnh/Video', _pickImage, Colors.green),
                _buildActionButton(
                    Icons.location_on, 'Check in', _pickLocation, Colors.red),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Dropdown chọn quyền hiển thị ---
  Widget _buildStatusDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedStatus,
          icon: const Icon(Icons.arrow_drop_down, size: 15),
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          items: const [
            DropdownMenuItem(
              value: 'public',
              child: Row(
                children: [
                  Icon(Icons.public, color: Colors.green, size: 18),
                  SizedBox(width: 6),
                  Text('Công khai'),
                ],
              ),
            ),
            DropdownMenuItem(
              value: 'private',
              child: Row(
                children: [
                  Icon(Icons.lock, color: Colors.red, size: 18),
                  SizedBox(width: 6),
                  Text('Riêng tư'),
                ],
              ),
            ),
          ],
          onChanged: (String? newValue) {
            if (newValue != null) {
              setState(() => _selectedStatus = newValue);
            }
          },
        ),
      ),
    );
  }

  // --- Các widget phụ ---
  Widget _buildImagePreview() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        alignment: Alignment.topRight,
        children: [
          Image.file(
            _imageFile!,
            width: double.infinity,
            height: 300,
            fit: BoxFit.cover,
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.black.withOpacity(0.6),
              child: IconButton(
                padding: EdgeInsets.zero,
                icon:
                const Icon(Icons.close, color: Colors.white, size: 16),
                onPressed: () => setState(() => _imageFile = null),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationChip() {
    return Chip(
      avatar: Icon(Icons.location_on, color: Colors.red[700], size: 18),
      label: Text(_selectedLocationName,
          style: const TextStyle(fontSize: 13)),
      onDeleted: () {
        setState(() {
          _selectedLocation = null;
          _selectedLocationName = '';
        });
      },
      deleteIconColor: Colors.grey[600],
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    );
  }

  Widget _buildActionButton(
      IconData icon, String label, VoidCallback onPressed, Color color) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, color: color),
      label: Text(
        label,
        style:
        TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}
