import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../controller/location_controller.dart';
import '../../models/prediction_model.dart';
import '../../../../shared/theme/colors.dart';

class LocationSearchDialog extends StatefulWidget {
  final MapController? mapController;

  /// Called with the picked position after a suggestion is selected.
  /// Used by map-less platforms (desktop) to trigger zone/confirm refresh.
  final void Function(Position position)? onLocationSelected;

  const LocationSearchDialog({super.key, this.mapController, this.onLocationSelected});

  @override
  State<LocationSearchDialog> createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<LocationSearchDialog> {
  final TextEditingController _controller = TextEditingController();
  List<PredictionModel> _predictionList = [];
  Timer? _debounce;
  String? _currentLocationText;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onSearchChanged);
    _loadCurrentLocation();
  }

  Future<void> _loadCurrentLocation() async {
    // Reverted - only apply location autofill to signup map, not set address map
  }

  void _onSearchChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _searchLocation(_controller.text);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _searchLocation(String text) {
    if (text.isNotEmpty) {
      Get.find<LocationController>()
          .searchLocation(context, text)
          .then((predictions) {
        setState(() {
          _predictionList = predictions;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: Brightness.light,
        textTheme: Theme.of(context).textTheme.copyWith(
              bodyLarge: const TextStyle(color: Color(0xFF000000)),
              bodyMedium: const TextStyle(color: Color(0xFF000000)),
              titleMedium: const TextStyle(color: Color(0xFF000000)),
            ),
        inputDecorationTheme: const InputDecorationTheme(
          hintStyle: TextStyle(color: Colors.grey),
        ),
      ),
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.search, color: GlayaColors.berry),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      style: TextStyle(
                        color: GlayaColors.berry,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      cursorColor: GlayaColors.berry,
                      decoration: InputDecoration(
                        hintText: _currentLocationText ?? 'Search location...',
                        border: InputBorder.none,
                        hintStyle: TextStyle(
                          color: _currentLocationText != null
                              ? GlayaColors.berry
                              : Colors.grey,
                          fontSize: 16,
                        ),
                      ),
                      autofocus: true,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _controller.clear();
                      setState(() {
                        _predictionList = [];
                      });
                    },
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 10),
              SizedBox(
                height: 200,
                child: _predictionList.isEmpty
                    ? const Center(
                        child: Text(
                          'Search for a location',
                          style: TextStyle(color: Color(0xFF000000)),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _predictionList.length,
                        itemBuilder: (context, index) {
                          return ListTile(
                            leading: Icon(Icons.location_on,
                                color: GlayaColors.berry),
                            title: Text(
                              _predictionList[index].description ?? '',
                              style: const TextStyle(color: Color(0xFF000000)),
                            ),
                            onTap: () {
                              final prediction = _predictionList[index];
                              if (prediction.latitude == null ||
                                  prediction.longitude == null) {
                                return;
                              }
                              Get.find<LocationController>()
                                  .setLocation(
                                LatLng(
                                    prediction.latitude!,
                                    prediction.longitude!),
                                prediction.description,
                                widget.mapController,
                              )
                                  .then((position) {
                                widget.onLocationSelected?.call(position);
                                Get.back();
                              });
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
