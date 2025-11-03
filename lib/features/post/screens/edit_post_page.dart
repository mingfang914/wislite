import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/features/home/services/post_service.dart';
import 'package:wislite/features/post/screens/map_selection_page.dart';
import 'package:wislite/features/post/widgets/user_info_header.dart';

class EditPostPage extends StatefulWidget {
  final Post postToEdit;

  const EditPostPage({super.key, required this.postToEdit});

  @override
  State<EditPostPage> createState() => _EditPostPageState();
}

class _EditPostPageState extends State<EditPostPage> {
  final PostService _postService = PostService();
  late TextEditingController _contentController;
  late TextEditingController _hashtagController;
  final ImagePicker _picker = ImagePicker();

  File? _newImageFile;
  String? _existingImageUrl;
  bool _removeExistingImage = false;
  LatLng? _selectedLocation;
  String _selectedLocationName = '';
  late String _selectedStatus;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(text: widget.postToEdit.content);
    _hashtagController =
        TextEditingController(text: widget.postToEdit.hashtag?.join(' ') ?? '');
    _selectedStatus = widget.postToEdit.status;
    _existingImageUrl = widget.postToEdit.imageUrl;

    if (widget.postToEdit.location != null) {
      _selectedLocation = LatLng(
        widget.postToEdit.location!.latitude,
        widget.postToEdit.location!.longitude,
      );
      _selectedLocationName =
      'Tại: ${_selectedLocation!.latitude.toStringAsFixed(4)}, ${_selectedLocation!.longitude.toStringAsFixed(4)}';
    }
  }

  @override
  void dispose() {
    _contentController.dispose();
    _hashtagController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? pickedFile =
    await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _newImageFile = File(pickedFile.path);
        _removeExistingImage = false;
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

  Future<void> _saveChanges() async {
    if (_contentController.text.trim().isEmpty &&
        _newImageFile == null &&
        _existingImageUrl == null &&
        !_removeExistingImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập nội dung hoặc giữ lại/chọn ảnh.')),
      );
      return;
    }

    if (!mounted) return;
    setState(() => _isLoading = true);

    GeoPoint? postLocation;
    if (_selectedLocation != null) {
      postLocation = GeoPoint(
        _selectedLocation!.latitude,
        _selectedLocation!.longitude,
      );
    }

    try {
      await _postService.editPost(
        postId: widget.postToEdit.postId,
        content: _contentController.text.trim(),
        hashtagInput: _hashtagController.text.trim(),
        location: postLocation,
        status: _selectedStatus,
        newImageFile: _newImageFile,
        removeExistingImage: _removeExistingImage,
        existingImageUrl: widget.postToEdit.imageUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cập nhật bài viết thành công!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cập nhật thất bại: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chỉnh sửa bài viết'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: TextButton(
              onPressed: _isLoading ? null : _saveChanges,
              child: _isLoading
                  ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2.5),
              )
                  : Text(
                'Lưu',
                style: TextStyle(
                  color: theme.primaryColor,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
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
            Row(
              children: [
                const Expanded(child: UserInfoHeader()),
                _buildStatusDropdown(),
              ],
            ),
            const SizedBox(height: 20),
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
            _buildImageSection(),
            const SizedBox(height: 16),
            TextField(
              controller: _hashtagController,
              decoration: InputDecoration(
                hintText: 'hashtag (vd: #wislite #cartoon)',
                prefixIcon: Icon(Icons.tag, color: Colors.grey[600]),
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
            const SizedBox(height: 8),
            if (_selectedLocationName.isNotEmpty) _buildLocationChip(),
            const Divider(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(
                    Icons.photo_library, 'Thay đổi ảnh', _pickImage, Colors.green),
                _buildActionButton(
                    Icons.location_on, 'Check in', _pickLocation, Colors.red),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageSection() {
    if (_newImageFile != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Image.file(_newImageFile!,
                width: double.infinity, height: 300, fit: BoxFit.cover),
            _buildRemoveImageButton(() {
              setState(() => _newImageFile = null);
            }),
          ],
        ),
      );
    } else if (_existingImageUrl != null &&
        _existingImageUrl!.isNotEmpty &&
        !_removeExistingImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            CachedNetworkImage(
              imageUrl: _existingImageUrl!,
              width: double.infinity,
              height: 300,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  Container(height: 300, color: Colors.grey[200]),
              errorWidget: (context, url, error) =>
                  Container(height: 300, color: Colors.grey[200], child: const Icon(Icons.error)),
            ),
            _buildRemoveImageButton(() {
              setState(() => _removeExistingImage = true);
            }),
          ],
        ),
      );
    } else {
      return const SizedBox.shrink();
    }
  }

  Widget _buildRemoveImageButton(VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: CircleAvatar(
        radius: 16,
        backgroundColor: Colors.black.withOpacity(0.6),
        child: IconButton(
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.close, color: Colors.white, size: 16),
          onPressed: onPressed,
        ),
      ),
    );
  }

  /// ✅ Dropdown trạng thái (public/private)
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
              color: Colors.black87, fontSize: 12, fontWeight: FontWeight.w500),
          items: const [
            DropdownMenuItem(
              value: 'public',
              child: Row(
                children: [
                  Icon(Icons.public, color: Colors.blue, size: 18),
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
            if (newValue != null) setState(() => _selectedStatus = newValue);
          },
        ),
      ),
    );
  }

  Widget _buildLocationChip() {
    return Chip(
      avatar: Icon(Icons.location_on, color: Colors.red[700], size: 18),
      label: Text(_selectedLocationName, style: const TextStyle(fontSize: 13)),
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
      label: Text(label,
          style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color)),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}
