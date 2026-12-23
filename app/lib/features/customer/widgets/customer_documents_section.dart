import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/weekday_constants.dart';
import '../../../data/models/customer.dart';
import '../../../data/models/id_proof.dart';
import '../../../data/providers.dart';
import 'nominee_bottom_sheet.dart';

/// Nominees and ID proofs section extracted from [CustomerContextCard].
class CustomerDocumentsSection extends ConsumerWidget {
  const CustomerDocumentsSection({
    super.key,
    required this.customer,
  });

  final Customer customer;

  Future<void> _callPhone(String phone) async {
    try {
      await launchUrl(Uri.parse('tel:$phone'));
    } catch (_) {}
  }

  Widget _buildHeader(BuildContext context, String title, IconData icon) {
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

  Widget _buildFilePlaceholder(AppColors colors, String type) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.badge, size: 40, color: colors.mutedFg.withValues(alpha: 0.6)),
          const SizedBox(height: 8),
          Text(
            'Offline $type Card',
            style: AppTypography.bodySmall.copyWith(
              color: colors.mutedFg,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Tap Open Document to view card details',
            style: AppTypography.labelSmall.copyWith(color: colors.mutedFg, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Future<void> _openProofDocument(
    BuildContext context,
    IdProof proof,
    String docUri,
    String filePath,
  ) async {
    try {
      String targetPath = filePath;
      if (docUri.startsWith('http')) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Downloading document...'),
              duration: Duration(milliseconds: 800),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        final extension = docUri.split('.').last.split('?').first;
        final client = HttpClient();
        try {
          final request = await client.getUrl(Uri.parse(docUri));
          final response = await request.close();
          if (response.statusCode != 200) {
            throw 'Download failed (status ${response.statusCode})';
          }
          final tempDir = await getTemporaryDirectory();
          final downloadedFile =
              File('${tempDir.path}/proof_${proof.id}_temp.$extension');
          await response.pipe(downloadedFile.openWrite());
          targetPath = downloadedFile.path;
        } finally {
          client.close();
        }
      }

      if (targetPath.isNotEmpty && File(targetPath).existsSync()) {
        if (Platform.isWindows) {
          await Process.run('explorer.exe', [targetPath]);
        } else if (Platform.isMacOS) {
          await Process.run('open', [targetPath]);
        } else if (Platform.isLinux) {
          await Process.run('xdg-open', [targetPath]);
        } else {
          final result = await OpenFilex.open(targetPath);
          if (result.type != ResultType.done) {
            throw result.message;
          }
        }
      } else if (context.mounted) {
        _showMockDocumentDialog(context, proof);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open document: $e'),
            behavior: SnackBarBehavior.fixed,
          ),
        );
      }
    }
  }

  void _showMockDocumentDialog(BuildContext context, IdProof proof) {
    final colors = context.colors;
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        backgroundColor: colors.surface,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.badge, color: colors.primary),
                      const SizedBox(width: 8),
                      Text(
                        '${proof.type} Document',
                        style: AppTypography.titleMedium
                            .copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Document Type: ${proof.type}',
                      style: AppTypography.bodySmall.copyWith(color: colors.mutedFg),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      proof.proofUrl.split('/').last,
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.foreground,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      customer.name.toUpperCase(),
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colors.foreground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    if (customer.nominees.isEmpty && customer.idProofs.isEmpty) {
      return const SizedBox.shrink();
    }
    final allCustomers = ref.watch(customersStreamProvider).value ?? const <Customer>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (customer.nominees.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const Divider(),
          const SizedBox(height: AppSpacing.md),
          _buildHeader(context, 'Nominees', Icons.people_outline),
          const SizedBox(height: AppSpacing.sm),
          ...customer.nominees.map((n) {
            final linked = findLinkedCustomerByPhone(
              allCustomers,
              n.phone,
              excludeCustomerId: customer.id,
            );
            return Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              elevation: 0,
              color: colors.muted.withValues(alpha: 0.25),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                side: BorderSide(
                  color: linked != null
                      ? colors.primary.withValues(alpha: 0.35)
                      : colors.border.withValues(alpha: 0.3),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md, vertical: 4),
                onTap: linked != null
                    ? () {
                        final day = WeekdayConstants.nameForId(linked.weekdayId);
                        context.push(Routes.customer(
                          day,
                          linked.placeId,
                          linked.areaId,
                          linked.id,
                        ));
                      }
                    : null,
                leading: CircleAvatar(
                  backgroundColor: colors.primary.withValues(alpha: 0.1),
                  radius: 16,
                  child: Icon(
                    linked != null ? Icons.verified_user_outlined : Icons.person,
                    size: 16,
                    color: colors.primary,
                  ),
                ),
                title: Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      n.name,
                      style: AppTypography.bodyMedium
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (linked != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Client · ${linked.customerCode}',
                          style: AppTypography.labelSmall.copyWith(
                            color: colors.primary,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                subtitle: Text(
                  '${n.relation ?? 'Nominee'}${n.phone.isNotEmpty ? ' · ${n.phone}' : ''}${linked != null ? ' · Tap to view profile' : ''}',
                  style: AppTypography.labelSmall,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (n.phone.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.phone_in_talk, size: 16),
                        onPressed: () => _callPhone(n.phone),
                        color: colors.primary,
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(6),
                      ),
                    if (linked != null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: colors.primary,
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
        if (customer.idProofs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          const Divider(),
          const SizedBox(height: AppSpacing.md),
          _buildHeader(context, 'ID Proofs', Icons.badge_outlined),
          const SizedBox(height: AppSpacing.sm),
          ...customer.idProofs.map((p) {
            final hasDoc = p.document != null;
            final isImage = hasDoc && p.document!.mimeType.startsWith('image/');
            final docUri = p.document?.localUri;
            final String filePath = (docUri != null && docUri.startsWith('file://'))
                ? Uri.parse(docUri).toFilePath()
                : (docUri ?? '');

            return Card(
              margin: const EdgeInsets.only(bottom: AppSpacing.sm),
              elevation: 0,
              color: colors.muted.withValues(alpha: 0.15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                side: BorderSide(color: colors.border.withValues(alpha: 0.3)),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(
                    isImage
                        ? Icons.image
                        : (p.document?.mimeType == 'application/pdf'
                            ? Icons.picture_as_pdf
                            : Icons.badge),
                    color: colors.primary,
                  ),
                  title: Text(
                    p.type,
                    style: AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    hasDoc ? p.document!.filename : 'No document uploaded',
                    style: AppTypography.bodySmall.copyWith(color: colors.mutedFg),
                  ),
                  children: [
                    if (hasDoc && docUri != null)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isImage)
                              Container(
                                height: 180,
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: colors.muted.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                      color: colors.border.withValues(alpha: 0.5)),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: docUri.startsWith('http')
                                      ? Image.network(
                                          docUri,
                                          fit: BoxFit.cover,
                                          cacheWidth: 600,
                                          errorBuilder: (_, __, ___) =>
                                              _buildFilePlaceholder(colors, p.type),
                                        )
                                      : (filePath.isNotEmpty && File(filePath).existsSync()
                                          ? Image.file(
                                              File(filePath),
                                              fit: BoxFit.cover,
                                              cacheWidth: 600,
                                              errorBuilder: (_, __, ___) =>
                                                  _buildFilePlaceholder(colors, p.type),
                                            )
                                          : _buildFilePlaceholder(colors, p.type)),
                                ),
                              )
                            else
                              Row(
                                children: [
                                  Icon(Icons.insert_drive_file,
                                      size: 36, color: colors.mutedFg),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.document!.filename,
                                          style: AppTypography.bodySmall,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${(p.document!.sizeBytes / 1024).toStringAsFixed(1)} KB',
                                          style: AppTypography.labelSmall
                                              .copyWith(color: colors.mutedFg),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: AppSpacing.sm),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 36),
                                backgroundColor: colors.primary,
                                foregroundColor: colors.primaryFg,
                              ),
                              onPressed: () =>
                                  _openProofDocument(context, p, docUri, filePath),
                              icon: const Icon(Icons.open_in_new, size: 14),
                              label: const Text('Open Document',
                                  style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
