import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart' as gc;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/custom_visual_loader.dart';
import '../../../data/models/location.dart';

class FullScreenMapDialog extends StatefulWidget {
  const FullScreenMapDialog({
    super.key,
    required this.initialLocation,
    required this.colors,
    required this.onLocationSelected,
  });

  final Location? initialLocation;
  final AppColors colors;
  final ValueChanged<Location?> onLocationSelected;

  @override
  State<FullScreenMapDialog> createState() => FullScreenMapDialogState();
}

class FullScreenMapDialogState extends State<FullScreenMapDialog> {
  GoogleMapController? _dialogMapController;
  LatLng? _tempLocation;
  String _tempAddress = '';
  bool _isSearching = false;
  bool _isLocating = false;
  final TextEditingController _searchController = TextEditingController();
  LatLng? _lastGeocodedLocation;
  MapType _mapType = MapType.normal;

  @override
  void initState() {
    super.initState();
    if (widget.initialLocation != null) {
      _tempLocation =
          LatLng(widget.initialLocation!.lat, widget.initialLocation!.lng);
    } else {
      _tempLocation = const LatLng(13.0827, 80.2707);
    }
    _reverseGeocode(_tempLocation!);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _dialogMapController?.dispose();
    super.dispose();
  }

  Future<void> _reverseGeocode(LatLng latLng) async {
    if (_lastGeocodedLocation != null &&
        (_lastGeocodedLocation!.latitude - latLng.latitude).abs() < 0.00001 &&
        (_lastGeocodedLocation!.longitude - latLng.longitude).abs() < 0.00001) {
      return;
    }
    _lastGeocodedLocation = latLng;
    try {
      List<gc.Placemark> placemarks = await gc.placemarkFromCoordinates(
        latLng.latitude,
        latLng.longitude,
      );
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final addressParts = [
          if (p.street != null && p.street!.isNotEmpty) p.street,
          if (p.subLocality != null && p.subLocality!.isNotEmpty) p.subLocality,
          if (p.locality != null && p.locality!.isNotEmpty) p.locality,
          if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty)
            p.administrativeArea,
          if (p.postalCode != null && p.postalCode!.isNotEmpty) p.postalCode,
          if (p.country != null && p.country!.isNotEmpty) p.country,
        ];
        setState(() {
          _tempAddress = addressParts.join(', ');
        });
      } else {
        setState(() {
          _tempAddress =
              '${latLng.latitude.toStringAsFixed(6)}, ${latLng.longitude.toStringAsFixed(6)}';
        });
      }
    } catch (e) {
      setState(() {
        _tempAddress =
            '${latLng.latitude.toStringAsFixed(6)}, ${latLng.longitude.toStringAsFixed(6)}';
      });
    }
  }

  Future<void> _searchAddress(String query) async {
    if (query.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSearching = true);

    try {
      List<gc.Location> locations = await gc.locationFromAddress(query);
      if (locations.isNotEmpty) {
        final first = locations.first;
        final latLng = LatLng(first.latitude, first.longitude);
        setState(() {
          _tempLocation = latLng;
        });

        _dialogMapController?.animateCamera(
          CameraUpdate.newLatLngZoom(latLng, 16.0),
        );

        await _reverseGeocode(latLng);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('No coordinates found for this location.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Search failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'GPS/Location services are disabled on the device.'),
              action: SnackBarAction(
                label: 'Enable',
                onPressed: () => Geolocator.openLocationSettings(),
              ),
            ),
          );
        }
        return;
      }

      ph.PermissionStatus status = await ph.Permission.locationWhenInUse.status;
      if (status.isDenied) {
        status = await ph.Permission.locationWhenInUse.request();
      }

      if (status.isGranted || status.isLimited) {
        Position position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        final latLng = LatLng(position.latitude, position.longitude);
        setState(() {
          _tempLocation = latLng;
        });
        _dialogMapController?.animateCamera(
          CameraUpdate.newLatLngZoom(latLng, 16.0),
        );
        await _reverseGeocode(latLng);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Permission denied.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not get location: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final hasPin = _tempLocation != null;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // Fullscreen Google Map
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _tempLocation ?? const LatLng(13.0827, 80.2707),
              zoom: 16.0,
            ),
            mapType: _mapType,
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: false,
            mapToolbarEnabled: false,
            gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
              Factory<OneSequenceGestureRecognizer>(
                () => EagerGestureRecognizer(),
              ),
            },
            onMapCreated: (controller) {
              _dialogMapController = controller;
            },
            onCameraMove: (position) {
              _tempLocation = position.target;
            },
            onCameraIdle: () {
              if (_tempLocation != null) {
                setState(() {});
                _reverseGeocode(_tempLocation!);
              }
            },
            onTap: (latLng) {
              _dialogMapController?.animateCamera(
                CameraUpdate.newLatLng(latLng),
              );
            },
          ),

          // Fixed pin overlay at the center of the screen
          Center(
            child: IgnorePointer(
              child: Transform.translate(
                  offset: const Offset(0, -22),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Subtly animating pulse/shadow circle under the pin tip
                      Positioned(
                        bottom: 0,
                        child: Container(
                          width: 10,
                          height: 5,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.location_on,
                        color: colors.destructive,
                        size: 44,
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Floating Search Bar at Top
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.transparent,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16.0, vertical: 12.0),
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back),
                          color: colors.foreground,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: _searchAddress,
                            style: TextStyle(
                              color: colors.foreground,
                              fontSize: 15,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Search address or place...',
                              hintStyle: AppTypography.bodyMedium
                                  .copyWith(color: colors.mutedFg),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              fillColor: Colors.transparent,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            color: colors.mutedFg,
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                              });
                            },
                          ),
                        IconButton(
                          icon: _isSearching
                              ? WaveDotLoader(
                                  color: colors.primary,
                                  dotSize: 4,
                                  spacing: 2,
                                )
                              : const Icon(Icons.search),
                          color: colors.primary,
                          onPressed: () =>
                              _searchAddress(_searchController.text),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Floating Controls (GPS & Zoom) Middle Right
          Positioned(
            right: 16,
            bottom: 220, // Sit nicely above the bottom location card
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Map Type Toggle Button (Satellite / Roadmap)
                FloatingActionButton.small(
                  heroTag: 'dialog_maptype_btn',
                  onPressed: () {
                    setState(() {
                      _mapType = _mapType == MapType.normal
                          ? MapType.hybrid
                          : MapType.normal;
                    });
                  },
                  backgroundColor: colors.background,
                  foregroundColor: colors.primary,
                  child: Icon(
                    _mapType == MapType.normal
                        ? Icons.satellite_outlined
                        : Icons.map_outlined,
                  ),
                ),
                const SizedBox(height: 12),

                // GPS Button
                FloatingActionButton.small(
                  heroTag: 'dialog_gps_btn',
                  onPressed: _isLocating ? null : _getCurrentLocation,
                  backgroundColor: colors.background,
                  foregroundColor: colors.primary,
                  child: _isLocating
                      ? WaveDotLoader(
                          color: colors.primary,
                          dotSize: 4,
                          spacing: 2,
                        )
                      : const Icon(Icons.gps_fixed),
                ),
                const SizedBox(height: 12),

                // Zoom Controls
                Container(
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      )
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.add, size: 20),
                        color: colors.foreground,
                        onPressed: () {
                          _dialogMapController
                              ?.animateCamera(CameraUpdate.zoomIn());
                        },
                      ),
                      Container(width: 20, height: 1, color: colors.border),
                      IconButton(
                        icon: const Icon(Icons.remove, size: 20),
                        color: colors.foreground,
                        onPressed: () {
                          _dialogMapController
                              ?.animateCamera(CameraUpdate.zoomOut());
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Floating Location Info Card at Bottom
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 15,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.location_on,
                              color: colors.destructive, size: 28),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SELECTED PIN POSITION',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: colors.mutedFg,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _tempAddress.isNotEmpty
                                      ? _tempAddress
                                      : 'Fetching address...',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: colors.foreground,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Lat: ${_tempLocation?.latitude.toStringAsFixed(6)}, Lng: ${_tempLocation?.longitude.toStringAsFixed(6)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.mutedFg,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: hasPin
                            ? () {
                                widget.onLocationSelected(Location(
                                  lat: double.parse(_tempLocation!.latitude
                                      .toStringAsFixed(6)),
                                  lng: double.parse(_tempLocation!.longitude
                                      .toStringAsFixed(6)),
                                  label: _tempAddress.isNotEmpty
                                      ? _tempAddress
                                      : 'Pinned Location (${_tempLocation!.latitude.toStringAsFixed(4)}, ${_tempLocation!.longitude.toStringAsFixed(4)})',
                                ));
                                Navigator.of(context).pop();
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.background,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        child: const Text(
                          'Confirm Pinned Location',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
