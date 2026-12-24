import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart' as gc;
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/custom_visual_loader.dart';
import '../../../data/models/location.dart';
import '../controllers/client_form_controller.dart';
import 'full_screen_map_dialog.dart';

class ClientLocationSection extends StatefulWidget {
  const ClientLocationSection({
    super.key,
    required this.location,
    required this.controller,
    required this.colors,
  });

  final Location? location;
  final NewClientController controller;
  final AppColors colors;

  @override
  State<ClientLocationSection> createState() => ClientLocationSectionState();
}

class ClientLocationSectionState extends State<ClientLocationSection> {
  GoogleMapController? _mapController;
  bool _isLocating = false;
  LatLng? _cameraCenter;
  bool _userInteracted = false;
  LatLng? _lastGeocodedLocation;
  bool _mapUnlocked = false;
  MapType _mapType = MapType.normal;
  bool _isInternalMapUpdate = false;

  void _unlockMap() {
    setState(() {
      _mapUnlocked = true;
    });
  }

  void _lockMap() {
    setState(() {
      _mapUnlocked = false;
    });
  }

  void _updateInlineLocation(LatLng target) {
    if (_lastGeocodedLocation != null &&
        (_lastGeocodedLocation!.latitude - target.latitude).abs() < 0.0001 &&
        (_lastGeocodedLocation!.longitude - target.longitude).abs() < 0.0001) {
      return;
    }
    _isInternalMapUpdate = true;
    widget.controller.setLocation(Location(
      lat: double.parse(target.latitude.toStringAsFixed(6)),
      lng: double.parse(target.longitude.toStringAsFixed(6)),
      label: 'Fetching address...',
    ));
    _reverseGeocodeInline(target);
  }

  Future<void> _reverseGeocodeInline(LatLng latLng) async {
    _lastGeocodedLocation = latLng;
    try {
      List<gc.Placemark> placemarks = await gc
          .placemarkFromCoordinates(
            latLng.latitude,
            latLng.longitude,
          )
          .timeout(const Duration(seconds: 4));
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
        _isInternalMapUpdate = true;
        widget.controller.setLocation(Location(
          lat: double.parse(latLng.latitude.toStringAsFixed(6)),
          lng: double.parse(latLng.longitude.toStringAsFixed(6)),
          label: addressParts.join(', '),
        ));
      } else {
        _isInternalMapUpdate = true;
        widget.controller.setLocation(Location(
          lat: double.parse(latLng.latitude.toStringAsFixed(6)),
          lng: double.parse(latLng.longitude.toStringAsFixed(6)),
          label:
              'Pinned Location (${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)})',
        ));
      }
    } catch (_) {
      _isInternalMapUpdate = true;
      widget.controller.setLocation(Location(
        lat: double.parse(latLng.latitude.toStringAsFixed(6)),
        lng: double.parse(latLng.longitude.toStringAsFixed(6)),
        label:
            'Pinned Location (${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)})',
      ));
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ClientLocationSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location != null &&
        widget.location != oldWidget.location &&
        _mapController != null) {
      if (_isInternalMapUpdate) {
        _isInternalMapUpdate = false;
        return;
      }
      _mapController!.animateCamera(
        CameraUpdate.newLatLng(
          LatLng(widget.location!.lat, widget.location!.lng),
        ),
      );
    }
  }

  Future<void> _requestLocationPermission() async {
    final colors = widget.colors;
    setState(() => _isLocating = true);

    try {
      // Check location permission status using permission_handler
      ph.PermissionStatus status = await ph.Permission.locationWhenInUse.status;
      if (status.isDenied) {
        status = await ph.Permission.locationWhenInUse.request();
      }

      if (status.isPermanentlyDenied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'Location permission is permanently denied. Please enable it in settings.'),
              action: SnackBarAction(
                label: 'Settings',
                onPressed: () => ph.openAppSettings(),
              ),
            ),
          );
        }
        return;
      }

      if (status.isGranted || status.isLimited) {
        // Check if location services are enabled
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

        Position? position;
        try {
          position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 8),
            ),
          );
        } catch (e) {
          try {
            position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.low,
                timeLimit: Duration(seconds: 5),
              ),
            );
          } catch (e2) {
            position = await Geolocator.getLastKnownPosition();
          }
        }

        if (mounted && position != null) {
          _userInteracted = false;
          final target = LatLng(position.latitude, position.longitude);
          widget.controller.setLocation(Location(
            lat: target.latitude,
            lng: target.longitude,
            label: 'Fetching address...',
          ));
          _reverseGeocodeInline(target);
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(target, 16.0),
          );

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('📍 Location updated to current GPS position'),
              duration: Duration(seconds: 2),
            ),
          );
        } else {
          throw 'Could not determine position';
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to acquire GPS location: $e'),
            backgroundColor: colors.destructive,
          ),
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
    final location = widget.location;

    // Use current location, or fallback to default Chennai center (13.0827, 80.2707)
    final double centerLat = location?.lat ?? 13.0827;
    final double centerLng = location?.lng ?? 80.2707;

    final hasLocation = location != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.map_outlined, size: 20, color: colors.primary),
                const SizedBox(width: AppSpacing.sm),
                Text('LOCATION',
                    style: AppTypography.labelLarge
                        .copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            // Location Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: hasLocation
                    ? colors.primary.withValues(alpha: 0.1)
                    : colors.muted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: hasLocation
                        ? colors.primary.withValues(alpha: 0.3)
                        : colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: hasLocation ? colors.primary : colors.mutedFg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    hasLocation ? 'Pinned' : 'Not Set',
                    style: AppTypography.bodySmall.copyWith(
                      color: hasLocation ? colors.primary : colors.mutedFg,
                      fontWeight: FontWeight.bold,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Map Preview Container
        Container(
          width: double.infinity,
          height: 220,
          decoration: BoxDecoration(
            color: colors.muted,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _mapUnlocked
                  ? colors.primary
                  : (hasLocation
                      ? colors.primary.withValues(alpha: 0.5)
                      : colors.border),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: ClipRRect(
            clipBehavior: Clip.none,
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                Listener(
                  onPointerDown: (_) {
                    if (_mapUnlocked) {
                      _userInteracted = true;
                    }
                  },
                  child: RepaintBoundary(
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(centerLat, centerLng),
                        zoom: 16.0,
                      ),
                      mapType: _mapType,
                      myLocationEnabled: false,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      compassEnabled: false,
                      mapToolbarEnabled: false,
                      scrollGesturesEnabled: true,
                      zoomGesturesEnabled: true,
                      rotateGesturesEnabled: true,
                      tiltGesturesEnabled: false,
                      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                      onMapCreated: (mapController) {
                        _mapController = mapController;
                      },
                      onCameraMoveStarted: () {
                        if (_mapUnlocked) {
                          _userInteracted = true;
                        }
                      },
                      onCameraMove: (position) {
                        _cameraCenter = position.target;
                      },
                      onCameraIdle: () {
                        if (_userInteracted && _cameraCenter != null) {
                          _userInteracted = false;
                          _updateInlineLocation(_cameraCenter!);
                        }
                      },
                    ),
                  ),
                ),
                // Map Type Toggle Button (Top Left)
                Positioned(
                  top: 10,
                  left: 10,
                  child: Material(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _mapType = _mapType == MapType.normal
                              ? MapType.hybrid
                              : MapType.normal;
                        });
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _mapType == MapType.normal
                                  ? Icons.satellite_outlined
                                  : Icons.map_outlined,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _mapType == MapType.normal ? 'Satellite' : 'Roadmap',
                              style: AppTypography.bodySmall.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!_mapUnlocked)
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: _unlockMap,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.15),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.touch_app,
                                    color: Colors.white, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Tap to interact with map',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_mapUnlocked)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        onTap: _lockMap,
                        borderRadius: BorderRadius.circular(20),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.lock_outline,
                                  color: Colors.white, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                'Lock Scroll',
                                style: AppTypography.bodySmall.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Fixed pin overlay at the center of the inline map preview
                Center(
                  child: IgnorePointer(
                    child: Transform.translate(
                        offset: const Offset(0, -18),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned(
                              bottom: 0,
                              child: Container(
                                width: 8,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.location_on,
                              color: colors.destructive,
                              size: 36,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Top Hint Banner
                // if (!hasLocation)
                //   Positioned(
                //     top: 10,
                //     left: 10,
                //     right: 10,
                //     child: IgnorePointer(
                //       child: AnimatedOpacity(
                //         opacity: 0.9,
                //         duration: const Duration(milliseconds: 300),
                //         child: Container(
                //           padding: const EdgeInsets.symmetric(
                //               horizontal: 10, vertical: 6),
                //           decoration: BoxDecoration(
                //             color: Colors.black.withValues(alpha: 0.7),
                //             borderRadius: BorderRadius.circular(20),
                //           ),
                //           child: Row(
                //             mainAxisSize: MainAxisSize.min,
                //             mainAxisAlignment: MainAxisAlignment.center,
                //             children: [
                //               const Icon(Icons.touch_app,
                //                   color: Colors.white, size: 14),
                //               const SizedBox(width: 6),
                //               const Text(
                //                 'Tap map or use GPS to pin client location',
                //                 style: TextStyle(
                //                     color: Colors.white,
                //                     fontSize: 10,
                //                     fontWeight: FontWeight.w500),
                //               ),
                //             ],
                //           ),
                //         ),
                //       ),
                //     ),
                //   ),

                // GPS Target Action Button Overlay (Bottom Left)
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: _isLocating ? null : _requestLocationPermission,
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: colors.background.withValues(alpha: 0.95),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            )
                          ],
                        ),
                        child: Center(
                          child: _isLocating
                              ? WaveDotLoader(
                                  color: colors.primary,
                                  dotSize: 4,
                                  spacing: 2,
                                )
                              : Icon(
                                  Icons.gps_fixed,
                                  color: colors.primary,
                                  size: 20,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Closer View Button Overlay (Bottom Right, above Zoom controls)
                Positioned(
                  bottom: 98,
                  right: 10,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: () => _openCloserViewDialog(context),
                      borderRadius: BorderRadius.circular(30),
                      child: Tooltip(
                        message: 'Open Closer View',
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: colors.background.withValues(alpha: 0.95),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              )
                            ],
                          ),
                          child: Center(
                            child: Icon(
                              Icons.open_in_full,
                              color: colors.primary,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Zoom Controls overlay (Bottom Right)
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.background.withValues(alpha: 0.95),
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
                        InkWell(
                          onTap: () {
                            _mapController
                                ?.animateCamera(CameraUpdate.zoomIn());
                          },
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(10.0),
                            child: Icon(Icons.add, size: 18),
                          ),
                        ),
                        Container(
                          width: 20,
                          height: 1,
                          color: colors.border,
                        ),
                        InkWell(
                          onTap: () {
                            _mapController
                                ?.animateCamera(CameraUpdate.zoomOut());
                          },
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(8),
                            bottomRight: Radius.circular(8),
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(10.0),
                            child: Icon(Icons.remove, size: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Selected Location Details Card (or a Get Location helper if null)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: hasLocation
              ? Container(
                  key: const ValueKey('has_location'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        )
                      ]),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colors.destructive.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.location_on,
                            color: colors.destructive, size: 20),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CLIENT PINNED POSITION',
                              style: AppTypography.bodySmall.copyWith(
                                color: colors.mutedFg,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (location.label != null &&
                                location.label!.isNotEmpty) ...[
                              Text(
                                location.label!,
                                style: AppTypography.bodyMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: colors.foreground,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                            ],
                            Text(
                              'Lat: ${location.lat.toStringAsFixed(6)}, Lng: ${location.lng.toStringAsFixed(6)}',
                              style: AppTypography.bodySmall.copyWith(
                                color: colors.mutedFg,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Actions
                      Column(
                        children: [
                          IconButton(
                            icon: Icon(Icons.clear,
                                color: colors.destructive, size: 20),
                            onPressed: () {
                              widget.controller.setLocation(null);
                              _lockMap();
                            },
                            tooltip: 'Clear location',
                          ),
                          IconButton(
                            icon: Icon(Icons.open_in_new,
                                color: colors.primary, size: 20),
                            onPressed: () async {
                              final url = Uri.parse(
                                  'https://www.google.com/maps/search/?api=1&query=${location.lat},${location.lng}');
                              if (await launchUrl(url,
                                  mode: LaunchMode.externalApplication)) {
                                // opened
                              }
                            },
                            tooltip: 'View in Google Maps',
                          ),
                        ],
                      )
                    ],
                  ),
                )
              : Container(
                  key: const ValueKey('no_location'),
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                  decoration: BoxDecoration(
                    color: colors.muted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: colors.border, style: BorderStyle.solid),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: colors.mutedFg, size: 20),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'No location pinned yet. Tap on the satellite map or use the GPS button to set the client\'s location.',
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.mutedFg),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  void _openCloserViewDialog(BuildContext context) {
    setState(() {
      _userInteracted = false;
    });
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Map Closer View',
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) {
        return FullScreenMapDialog(
          initialLocation: widget.location,
          colors: widget.colors,
          onLocationSelected: (Location? newLocation) {
            widget.controller.setLocation(newLocation);
          },
        );
      },
    );
  }
}

// ─── ID Proofs Block ─────────────────────────────────────
