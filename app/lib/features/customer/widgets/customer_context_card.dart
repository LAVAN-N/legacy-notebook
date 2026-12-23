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
import '../../../data/providers.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../route/controllers/route_controller.dart';
import '../controllers/customer_controller.dart';
import 'customer_documents_section.dart';

final _customerRouteLabelProvider = FutureProvider.autoDispose
    .family<String, ({String weekdayId, String placeId, String areaId})>(
        (ref, key) async {
  final dayName = WeekdayConstants.nameForId(key.weekdayId);
  final routeRepo = ref.read(routeRepositoryProvider);
  final parts = <String>[dayName];

  try {
    if (key.placeId.isNotEmpty) {
      final places = await routeRepo.getPlacesByWeekday(key.weekdayId);
      for (final p in places) {
        if (p.id == key.placeId) {
          parts.add(p.name);
          break;
        }
      }
    }
    if (key.areaId.isNotEmpty && key.placeId.isNotEmpty) {
      final areas = await routeRepo.getAreasByPlace(key.placeId);
      for (final a in areas) {
        if (a.id == key.areaId) {
          parts.add(a.name);
          break;
        }
      }
    }
  } catch (_) {}

  return parts.join(' · ');
});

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

  Future<void> _openWhatsApp(String phone) async {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final normalized = digits.length == 10 ? '91$digits' : digits;
    try {
      await launchUrl(
        Uri.parse('https://wa.me/$normalized'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  Widget _buildPhoneActionButton(
    AppColors colors, {
    required bool isWhatsApp,
  }) {
    final primary = customer.phone.trim();
    final alternate = customer.alternatePhone?.trim() ?? '';
    final launch = isWhatsApp ? _openWhatsApp : _callPhone;
    final accentColor = isWhatsApp ? colors.success : colors.primary;
    final iconWidget = isWhatsApp
        ? _WhatsAppIcon(size: 20, color: accentColor)
        : Icon(Icons.call_outlined, size: 20, color: accentColor);

    if (alternate.isEmpty || alternate == primary) {
      return IconButton(
        tooltip: isWhatsApp ? 'WhatsApp' : 'Call',
        icon: iconWidget,
        onPressed: () => launch(primary),
      );
    }

    PopupMenuItem<String> buildItem(String label, String phone) {
      return PopupMenuItem<String>(
        value: phone,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            isWhatsApp
                ? _WhatsAppIcon(size: 16, color: accentColor)
                : Icon(Icons.call_outlined, size: 16, color: accentColor),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppTypography.labelSmall.copyWith(
                    color: colors.mutedFg,
                    fontSize: 10,
                  ),
                ),
                Text(
                  phone,
                  style: AppTypography.bodySmall.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      tooltip: isWhatsApp ? 'WhatsApp' : 'Call',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 4),
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: colors.border.withValues(alpha: 0.5)),
      ),
      onSelected: (phone) => launch(phone),
      itemBuilder: (_) => [
        buildItem('Primary Phone', primary),
        buildItem('Alternate Phone', alternate),
      ],
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: iconWidget,
      ),
    );
  }

  String _formatSinceDuration(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final created = DateTime(date.year, date.month, date.day);
    final days = today.difference(created).inDays;
    if (days < 1) return 'Since today';
    if (days < 30) return 'Since ${days}d';
    if (days < 365) return 'Since ${(days / 30).floor()}mo';
    return 'Since ${(days / 365).floor()}yr';
  }

  String _formatFullDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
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
    final routeLabelAsync = ref.watch(
      _customerRouteLabelProvider((
        weekdayId: customer.weekdayId,
        placeId: customer.placeId,
        areaId: customer.areaId,
      )),
    );
    final routeLabel = routeLabelAsync.value ??
        WeekdayConstants.nameForId(customer.weekdayId);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Action-First Identity Header
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.05),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppRadius.lg),
                topRight: Radius.circular(AppRadius.lg),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Avatar(
                          name: customer.name,
                          profileUrl: customer.profileUrl,
                          size: 52,
                        ),
                        Positioned(
                          top: -1,
                          right: -1,
                          child: Tooltip(
                            message: customer.status.replaceAll('_', ' '),
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.surface,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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
                          const SizedBox(height: 2),
                          Text(
                            customer.customerCode,
                            style: AppTypography.bodySmall.copyWith(
                              color: colors.mutedFg,
                              fontWeight: FontWeight.w400,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    _buildPhoneActionButton(colors, isWhatsApp: false),
                    _buildPhoneActionButton(colors, isWhatsApp: true),
                    IconButton(
                      tooltip: 'Edit customer',
                      icon: Icon(Icons.edit_outlined,
                          size: 20, color: colors.primary),
                      onPressed: () async {
                        await context.push(
                          '${Routes.newClient}?source=client_card',
                          extra: customer,
                        );
                        if (context.mounted) {
                          ref.invalidate(
                              customerDetailControllerProvider(customer.id));
                          ref.invalidate(dashboardControllerProvider);
                          ref.invalidate(
                              areaCustomersProvider(customer.areaId));
                          ref.invalidate(placeAreasProvider(customer.placeId));
                          ref.invalidate(
                              weekdayPlacesProvider(customer.weekdayId));
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Categorized Info Cells (full-width balanced grid)
                SizedBox(
                  width: double.infinity,
                  child: _CategorizedInfoCell(
                    category: 'ROUTE',
                    icon: Icons.route_outlined,
                    value: routeLabel,
                    colors: colors,
                    maxLines: 2,
                  ),
                ),
                if (customer.residenceType != null ||
                    customer.yearsAtAddress != null ||
                    createdDate != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (customer.residenceType != null ||
                          customer.yearsAtAddress != null)
                        Expanded(
                          child: _CategorizedInfoCell(
                            category: 'RESIDENCE',
                            icon: Icons.home_outlined,
                            value: [
                              if (customer.residenceType != null)
                                customer.residenceType == 'OWN'
                                    ? 'Own House'
                                    : 'Rented House',
                              if (customer.yearsAtAddress != null)
                                '${customer.yearsAtAddress} ${customer.yearsAtAddress == 1 ? 'yr' : 'yrs'}',
                            ].join(' · '),
                            colors: colors,
                          ),
                        ),
                      if ((customer.residenceType != null ||
                              customer.yearsAtAddress != null) &&
                          createdDate != null)
                        const SizedBox(width: 8),
                      if (createdDate != null)
                        Expanded(
                          child: Tooltip(
                            message: _formatFullDate(createdDate!),
                            child: _CategorizedInfoCell(
                              category: 'MEMBER',
                              icon: Icons.event_available_outlined,
                              value: _formatSinceDuration(createdDate!),
                              colors: colors,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 3. Contact Section
                _buildSectionHeader(
                    context, 'Contact', Icons.contact_phone_outlined),
                const SizedBox(height: AppSpacing.sm),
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

                const SizedBox(height: AppSpacing.lg),
                const Divider(),
                const SizedBox(height: AppSpacing.md),

                // 4. Location, Map & Place Photos
                _buildSectionHeader(
                    context, 'Location & Place', Icons.location_on_outlined),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  customer.address,
                  style: AppTypography.bodyMedium.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (customer.landmark != null &&
                    customer.landmark!.isNotEmpty) ...[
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
                    style: AppTypography.labelSmall.copyWith(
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

                if (customer.notes != null && customer.notes!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const Divider(),
                  const SizedBox(height: AppSpacing.md),
                  _buildSectionHeader(context, 'Notes', Icons.notes_outlined),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.muted.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                          color: colors.border.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      customer.notes!,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.foreground),
                    ),
                  ),
                ],

                // 5. Nominees & ID Proofs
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
                    style:
                        AppTypography.labelSmall.copyWith(color: colors.mutedFg),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => _openMap(loc.lat, loc.lng),
                  icon: const Icon(Icons.directions, size: 14),
                  label:
                      const Text('Open Maps', style: TextStyle(fontSize: 12)),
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

  Widget _buildContactTile({
    required String label,
    required String phone,
    required IconData icon,
    required AppColors colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.muted.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: colors.muted,
            radius: 14,
            child: Icon(icon, size: 14, color: colors.mutedFg),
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
    );
  }
}

class _CategorizedInfoCell extends StatelessWidget {
  const _CategorizedInfoCell({
    required this.category,
    required this.icon,
    required this.value,
    required this.colors,
    this.maxLines = 1,
  });

  final String category;
  final IconData icon;
  final String value;
  final AppColors colors;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            category,
            style: AppTypography.labelSmall.copyWith(
              color: colors.mutedFg,
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: colors.primary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  value,
                  style: AppTypography.labelSmall.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhatsAppIcon extends StatelessWidget {
  const _WhatsAppIcon({
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _WhatsAppIconPainter(color: color),
      ),
    );
  }
}

class _WhatsAppIconPainter extends CustomPainter {
  const _WhatsAppIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Speech bubble outline with bottom-left tail
    final bubble = Path()
      ..moveTo(12.0 * s, 2.5 * s)
      ..cubicTo(6.75 * s, 2.5 * s, 2.5 * s, 6.65 * s, 2.5 * s, 11.75 * s)
      ..cubicTo(2.5 * s, 13.55 * s, 3.05 * s, 15.2 * s, 4.0 * s, 16.65 * s)
      ..lineTo(2.7 * s, 21.3 * s)
      ..lineTo(7.55 * s, 20.0 * s)
      ..cubicTo(8.9 * s, 20.65 * s, 10.4 * s, 21.0 * s, 12.0 * s, 21.0 * s)
      ..cubicTo(17.25 * s, 21.0 * s, 21.5 * s, 16.85 * s, 21.5 * s, 11.75 * s)
      ..cubicTo(21.5 * s, 6.65 * s, 17.25 * s, 2.5 * s, 12.0 * s, 2.5 * s)
      ..close();
    canvas.drawPath(bubble, stroke);

    // Inner handset glyph
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final phone = Path()
      ..moveTo(9.1 * s, 7.6 * s)
      ..cubicTo(8.85 * s, 7.6 * s, 8.45 * s, 7.75 * s, 8.15 * s, 8.05 * s)
      ..cubicTo(7.7 * s, 8.5 * s, 7.5 * s, 9.2 * s, 7.65 * s, 10.0 * s)
      ..cubicTo(7.9 * s, 11.35 * s, 8.75 * s, 12.8 * s, 10.0 * s, 14.0 * s)
      ..cubicTo(11.25 * s, 15.2 * s, 12.7 * s, 16.0 * s, 14.05 * s, 16.2 * s)
      ..cubicTo(14.85 * s, 16.3 * s, 15.55 * s, 16.05 * s, 16.0 * s, 15.6 * s)
      ..cubicTo(16.25 * s, 15.35 * s, 16.4 * s, 14.95 * s, 16.4 * s, 14.65 * s)
      ..cubicTo(16.4 * s, 14.4 * s, 16.25 * s, 14.25 * s, 16.0 * s, 14.12 * s)
      ..lineTo(14.35 * s, 13.3 * s)
      ..cubicTo(14.1 * s, 13.18 * s, 13.85 * s, 13.25 * s, 13.65 * s, 13.48 * s)
      ..lineTo(13.05 * s, 14.18 * s)
      ..cubicTo(12.25 * s, 13.85 * s, 11.45 * s, 13.25 * s, 10.8 * s, 12.55 * s)
      ..cubicTo(10.25 * s, 11.95 * s, 9.85 * s, 11.3 * s, 9.6 * s, 10.7 * s)
      ..lineTo(10.25 * s, 10.05 * s)
      ..cubicTo(10.45 * s, 9.85 * s, 10.5 * s, 9.6 * s, 10.4 * s, 9.35 * s)
      ..lineTo(9.65 * s, 7.95 * s)
      ..cubicTo(9.52 * s, 7.72 * s, 9.32 * s, 7.6 * s, 9.1 * s, 7.6 * s)
      ..close();
    canvas.drawPath(phone, fill);
  }

  @override
  bool shouldRepaint(covariant _WhatsAppIconPainter oldDelegate) =>
      oldDelegate.color != color;
}
