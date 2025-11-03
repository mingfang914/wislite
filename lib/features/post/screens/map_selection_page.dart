import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';

class MapSelectionPage extends StatefulWidget {
  const MapSelectionPage({super.key});

  @override
  State<MapSelectionPage> createState() => _MapSelectionPageState();
}

class _MapSelectionPageState extends State<MapSelectionPage> {
  // Vị trí mặc định (Sài Gòn) nếu không lấy được vị trí
  static const _initialCameraPosition = CameraPosition(
    target: LatLng(10.776530, 106.700980),
    zoom: 14.0,
  );

  GoogleMapController? _mapController;
  LatLng? _selectedLocation;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  /// [HÀM MỚI] Lấy vị trí hiện tại của người dùng
  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // 1. Kiểm tra xem dịch vụ vị trí có được bật không
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dịch vụ vị trí trên thiết bị đã bị tắt.')),
        );
      }
      return;
    }

    // 2. Kiểm tra quyền
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission(); // Yêu cầu quyền
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Bạn đã từ chối quyền truy cập vị trí.')),
          );
        }
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // Quyền bị từ chối vĩnh viễn
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quyền vị trí đã bị từ chối vĩnh viễn. Vui lòng vào cài đặt để bật.')),
        );
      }
      return;
    }

    // 3. Khi đã có quyền, lấy vị trí
    try {
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      LatLng currentLocation = LatLng(position.latitude, position.longitude);

      // 4. Di chuyển camera đến vị trí hiện tại
      _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: currentLocation, zoom: 15.0),
        ),
      );

      // 5. Tự động đặt marker tại vị trí đó
      _onMapTapped(currentLocation);

    } catch (e) {
      print("Lỗi khi lấy vị trí: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể lấy vị trí hiện tại: $e')),
        );
      }
    }
  }

  void _onMapTapped(LatLng location) {
    setState(() {
      _selectedLocation = location;
      _markers = {
        Marker(
          markerId: const MarkerId('selected-location'),
          position: location,
          infoWindow: const InfoWindow(title: 'Vị trí đã chọn'),
        ),
      };
    });
  }

  void _confirmSelection() {
    // Trả về vị trí đã chọn cho trang trước đó
    Navigator.of(context).pop(_selectedLocation);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chọn vị trí của bạn'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            // Nút xác nhận chỉ bật khi đã chọn vị trí
            onPressed: _selectedLocation != null ? _confirmSelection : null,
          )
        ],
      ),
      body: GoogleMap(
        initialCameraPosition: _initialCameraPosition,
        // <-- Gán controller khi bản đồ được tạo
        onMapCreated: (GoogleMapController controller) {
          _mapController = controller;
        },
        onTap: _onMapTapped,
        markers: _markers,
        myLocationButtonEnabled: true,
        myLocationEnabled: true,
      ),
    );
  }
}