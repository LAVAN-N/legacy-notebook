import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/weekday_constants.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/models/customer.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../route/controllers/route_controller.dart';
import '../controllers/customer_controller.dart';
import 'customer_documents_section.dart';

class CustomerContextCard extends ConsumerWidget {
  const CustomerContextCard({
    super.key,
    required this.customer,
    this.createdDate,
  });

  final Customer customer;
  final DateTime? createdDate;

  Future<void> _callPhone(String phone) async {
    try {
      await launchUrl(Uri.parse('tel:$phone'));
    } catch (_) {}
  }

  Future<void> _openMap(double lat, double lng) async {
    try {
      await launchUrl(Uri.parse('https://www.google.com/maps?q=$lat,$lng'));
    } catch (_) {}
  }

  Color _getStatusColor(String status, AppColors colors) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        return colors.success;
      case 'INACTIVE':
      case 'DO_NOT_VISIT':
        return colors.danger;
      default:
        return colors.mutedFg;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final statusColor = _getStatusColor(customer.status, colors);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.05),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppRadius.lg),
                topRight: Radius.circular(AppRadius.lg),
              ),
            ),
            child: Row(
              children: [
                Avatar(
                  name: customer.name,
                  profileUrl: customer.profileUrl,
                  size: 56,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer.name,
                        style: AppTypography.titleLarge.copyWith(
                          color: colors.foreground,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            customer.customerCode,
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.mutedFg,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.calendar_today,
                                  size: 12, color: colors.mutedFg),
                              const SizedBox(width: 4),
                              Text(
                                WeekdayConstants.nameForId(customer.weekdayId),
                                style: AppTypography.labelSmall
                                    .copyWith(color: colors.mutedFg),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                  color: statusColor.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              customer.status.replaceAll('_', ' '),
                              style: AppTypography.labelSmall.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 9,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Edit customer',
                  icon: Icon(Icons.edit, size: 20, color: colors.primary),
                  onPressed: () async {
                    await context.push(
                      '${Routes.newClient}?source=client_card',
                      extra: customer,
                    );
                    if (context.mounted) {
                      ref.invalidate(customerDetailControllerProvider(customer.id));
                      ref.invalidate(dashboardControllerProvider);
                      ref.invalidate(areaCustomersProvider(customer.areaId));
                      ref.invalidate(placeAreasProvider(customer.placeId));
                      ref.invalidate(weekdayPlacesProvider(customer.weekdayId));
                    }
                  },
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionHeader(context, 'Personal Details', Icons.person_outline),
                const SizedBox(height: AppSpacing.md),
                _buildInfoGrid([
                  _InfoItem(
                    label: 'Client Since',
                    value: createdDate != null
                        ? '${createdDate!.day.toString().padLeft(2, '0')}-${createdDate!.month.toString().padLeft(2, '0')}-${createdDate!.year}'
                        : 'Not Available',
                    icon: Icons.calendar_today_outlined,
                  ),
                  _InfoItem(
                    label: 'House Type',
                    value: customer.residenceType == 'OWN'
                        ? 'Own House'
                        : (customer.residenceType == 'RENTED'
                            ? 'Rented House'
                            : 'Not Specified'),
                    icon: Icons.home_outlined,
                  ),
                  _InfoItem(
                    label: 'Years at Address',
                    value: customer.yearsAtAddress != null
                        ? '${customer.yearsAtAddress} ${customer.yearsAtAddress == 1 ? 'year' : 'years'}'
                        : 'Not Provided',
                    icon: Icons.timelapse_outlined,
                  ),
                  _InfoItem(
                    label: 'Route',
                    value: '${customer.placeId} / ${customer.areaId}',
                    icon: Icons.alt_route,
                  ),
                ], colors),

                const SizedBox(height: AppSpacing.lg),
                const Divider(),
                const SizedBox(height: AppSpacing.md),

                _buildSectionHeader(context, 'Contact & Notes', Icons.contact_phone_outlined),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: _buildContactTile(
                        label: 'Primary Phone',
                        phone: customer.phone,
                        icon: Icons.call,
                        colors: colors,
                      ),
                    ),
                    if (customer.alternatePhone != null &&
                        customer.alternatePhone!.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _buildContactTile(
                          label: 'Alternate Phone',
                          phone: customer.alternatePhone!,
                          icon: Icons.phone_android,
                          colors: colors,
                        ),
                      ),
                    ],
                  ],
                ),
                if (customer.notes != null && customer.notes!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.muted.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: colors.border.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notes',
                          style: AppTypography.labelSmall.copyWith(
                            color: colors.mutedFg,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          customer.notes!,
                          style: AppTypography.bodySmall.copyWith(
                            color: colors.foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.lg),
                const Divider(),
                const SizedBox(height: AppSpacing.md),

                // Lightweight Address & 1-Tap Maps card (replaces heavy inline GoogleMap)
                _buildSectionHeader(context, 'Location', Icons.location_on_outlined),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  customer.address,
                  style: AppTypography.bodyMedium.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (customer.landmark != null && customer.landmark!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Landmark: ${customer.landmark}',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.mutedFg,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                _buildLocationCard(colors),

                if (customer.placePhotos.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Place Photos (${customer.placePhotos.length})',
                    style: AppTypography.labelMedium.copyWith(
                      color: colors.mutedFg,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 84,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: customer.placePhotos.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final path = customer.placePhotos[idx];
                        return GestureDetector(
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) => Dialog(
                              child: path.startsWith('http')
                                  ? Image.network(path, fit: BoxFit.contain)
                                  : Image.file(File(path), fit: BoxFit.contain),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: path.startsWith('http')
                                ? Image.network(path,
                                    width: 84,
                                    height: 84,
                                    fit: BoxFit.cover,
                                    cacheWidth: 250)
                                : Image.file(File(path),
                                    width: 84,
                                    height: 84,
                                    fit: BoxFit.cover,
                                    cacheWidth: 250),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                // Extracted Nominees & ID Proofs section
                CustomerDocumentsSection(customer: customer),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard(AppColors colors) {
    final loc = customer.location;
    if (loc == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.muted.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: colors.border.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_off_outlined, size: 16, color: colors.mutedFg),
            const SizedBox(width: 8),
            Text(
              'No location pinned',
              style: AppTypography.labelMedium.copyWith(color: colors.mutedFg),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            height: 160,
            child: GoogleMap(
              liteModeEnabled: true,
              initialCameraPosition: CameraPosition(
                target: LatLng(loc.lat, loc.lng),
                zoom: 15.0,
              ),
              mapType: MapType.normal,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              markers: {
                Marker(
                  markerId: MarkerId(customer.id),
                  position: LatLng(loc.lat, loc.lng),
                  infoWindow: InfoWindow(title: customer.name),
                ),
              },
              onTap: (_) => _openMap(loc.lat, loc.lng),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Coordinates: ${loc.lat.toStringAsFixed(5)}, ${loc.lng.toStringAsFixed(5)}',
                    style: AppTypography.labelSmall.copyWith(color: colors.mutedFg),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _openMap(loc.lat, loc.lng),
                  icon: const Icon(Icons.directions, size: 14),
                  label: const Text('Open Maps', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title, IconData icon) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: AppTypography.titleSmall.copyWith(
            color: colors.foreground,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoGrid(List<_InfoItem> items, AppColors colors) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = (constraints.maxWidth - AppSpacing.md) / 2;
        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: items
              .map(
                (item) => SizedBox(
                  width: width,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(item.icon,
                          size: 16, color: colors.mutedFg.withValues(alpha: 0.8)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label,
                              style: AppTypography.labelSmall
                                  .copyWith(color: colors.mutedFg, fontSize: 10),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.value,
                              style: AppTypography.bodySmall.copyWith(
                                color: colors.foreground,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildContactTile({
    required String label,
    required String phone,
    required IconData icon,
    required AppColors colors,
  }) {
    return InkWell(
      onTap: () => _callPhone(phone),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: colors.primary.withValues(alpha: 0.15)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: colors.primary.withValues(alpha: 0.1),
              radius: 14,
              child: Icon(icon, size: 14, color: colors.primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTypography.labelSmall
                        .copyWith(color: colors.mutedFg, fontSize: 9),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    phone,
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoItem {
  const _InfoItem({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;
}
