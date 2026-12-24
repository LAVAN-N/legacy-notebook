import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/compact_dropdown_form_field.dart';
import '../../../data/models/id_proof.dart';
import '../../../data/providers.dart';
import '../controllers/client_form_controller.dart';

class ClientIdProofsSection extends ConsumerStatefulWidget {
  const ClientIdProofsSection({
    super.key,
    required this.idProofs,
    required this.controller,
    required this.colors,
  });

  final List<IdProof> idProofs;
  final NewClientController controller;
  final AppColors colors;

  @override
  ConsumerState<ClientIdProofsSection> createState() => ClientIdProofsSectionState();
}

class ClientIdProofsSectionState extends ConsumerState<ClientIdProofsSection> {
  String? _selectedType;

  void _showAddProofTypeDialog() async {
    final colors = widget.colors;
    final addCtrl = TextEditingController();
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Add Proof Type', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: addCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Proof Type Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, addCtrl.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    
    if (result != null && result.isNotEmpty && mounted) {
      final configRepo = ref.read(configRepositoryProvider);
      final current = await configRepo.getProofTypes();
      if (!current.contains(result)) {
        current.add(result);
        await configRepo.saveProofTypes(current);
      }
      setState(() {
        _selectedType = result;
      });
    }
  }

  void _showEditProofTypeDialog(String oldType) async {
    final colors = widget.colors;
    final editCtrl = TextEditingController(text: oldType);
    
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Edit Proof Type', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: editCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Proof Type Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, editCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    
    if (result != null && result.isNotEmpty && result != oldType && mounted) {
      final configRepo = ref.read(configRepositoryProvider);
      final current = await configRepo.getProofTypes();
      final idx = current.indexOf(oldType);
      if (idx != -1) {
        current[idx] = result;
        await configRepo.saveProofTypes(current);
      }
      setState(() {
        _selectedType = result;
      });
    }
  }

  void _showDeleteProofTypeDialog(String type) async {
    final colors = widget.colors;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: colors.background,
        title: Text('Delete Proof Type', style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete proof type "$type"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: colors.mutedFg)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.destructive),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    
    if (confirm == true && mounted) {
      final configRepo = ref.read(configRepositoryProvider);
      final current = await configRepo.getProofTypes();
      current.remove(type);
      await configRepo.saveProofTypes(current);
      setState(() {
        _selectedType = null;
      });
    }
  }

  Future<void> _processPickedFile(
      String path, String filename, int sizeBytes) async {
    String mimeType = 'image/jpeg';
    if (filename.toLowerCase().endsWith('.pdf')) {
      mimeType = 'application/pdf';
    } else if (filename.toLowerCase().endsWith('.png')) {
      mimeType = 'image/png';
    }

    final proof = IdProof(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: _selectedType!,
      proofUrl: Uri.file(path).toString(),
      document: IdProofDocument(
        filename: filename,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
        localUri: Uri.file(path).toString(),
      ),
    );
    widget.controller.addIdProof(proof);
    setState(() {
      _selectedType = null;
    });
  }

  void _showErrorSnackBar(dynamic e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking file: $e')),
      );
    }
  }

  void _openFilePicker() async {
    if (_selectedType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an ID proof type first')),
      );
      return;
    }

    final colors = widget.colors;

    showModalBottomSheet(
      context: context,
      backgroundColor: colors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  children: [
                    Text(
                      'Choose Upload Method',
                      style: AppTypography.titleMedium
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.camera_alt, color: colors.primary),
                title: const Text('Take Photo',
                    style: TextStyle(fontWeight: FontWeight.w500)),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    final picker = ImagePicker();
                    final XFile? image = await picker.pickImage(
                      source: ImageSource.camera,
                      imageQuality: 85,
                    );
                    if (image != null) {
                      final sizeBytes = await image.length();
                      await _processPickedFile(
                          image.path, image.name, sizeBytes);
                    }
                  } catch (e) {
                    _showErrorSnackBar(e);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library, color: colors.primary),
                title: const Text('Choose from Gallery',
                    style: TextStyle(fontWeight: FontWeight.w500)),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    final picker = ImagePicker();
                    final XFile? image = await picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 85,
                    );
                    if (image != null) {
                      final sizeBytes = await image.length();
                      await _processPickedFile(
                          image.path, image.name, sizeBytes);
                    }
                  } catch (e) {
                    _showErrorSnackBar(e);
                  }
                },
              ),
              ListTile(
                leading: Icon(Icons.file_present, color: colors.primary),
                title: const Text('Select Document (PDF / Image)',
                    style: TextStyle(fontWeight: FontWeight.w500)),
                onTap: () async {
                  Navigator.pop(context);
                  try {
                    FilePickerResult? result =
                        await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
                    );
                    if (result != null && result.files.single.path != null) {
                      final file = result.files.single;
                      await _processPickedFile(
                          file.path!, file.name, file.size);
                    }
                  } catch (e) {
                    _showErrorSnackBar(e);
                  }
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }

  void _viewIdProof(IdProof p) async {
    final doc = p.document;
    if (doc == null || doc.localUri.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No document file associated with this ID proof')),
      );
      return;
    }

    try {
      final String uriString = doc.localUri;
      final String filePath = uriString.startsWith('file://')
          ? Uri.parse(uriString).toFilePath()
          : uriString;

      if (doc.mimeType.startsWith('image/')) {
        showDialog(
          context: context,
          builder: (context) => Dialog(
            backgroundColor: widget.colors.background,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppBar(
                  title: Text(doc.filename, style: AppTypography.titleMedium),
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: InteractiveViewer(
                      child: uriString.startsWith('http')
                          ? CachedNetworkImage(
                              imageUrl: uriString,
                              fit: BoxFit.contain,
                              memCacheWidth: 1200,
                              maxWidthDiskCache: 1200,
                              errorWidget: (context, url, error) =>
                                  Center(child: Text('Could not load image: $error')),
                            )
                          : (File(filePath).existsSync()
                              ? Image.file(
                                  File(filePath),
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Center(child: Text('Could not load image file: $error')),
                                )
                              : Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16.0),
                                    child: Text('File not found: $filePath',
                                        style: AppTypography.bodyMedium),
                                  ),
                                )),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        if (uriString.startsWith('http')) {
          final fileUri = Uri.parse(uriString);
          final launched = await launchUrl(fileUri, mode: LaunchMode.externalApplication);
          if (!launched) {
            throw 'Could not launch URL';
          }
        } else {
          if (Platform.isWindows) {
            await Process.run('explorer.exe', [filePath]);
          } else if (Platform.isMacOS) {
            await Process.run('open', [filePath]);
          } else if (Platform.isLinux) {
            await Process.run('xdg-open', [filePath]);
          } else {
            final result = await OpenFilex.open(filePath);
            if (result.type != ResultType.done) {
              throw result.message;
            }
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening file: $e'),
            behavior: SnackBarBehavior.fixed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final proofs = widget.idProofs;

    final proofTypesAsync = ref.watch(proofTypesStreamProvider);
    final proofTypes = proofTypesAsync.value ?? ['Aadhaar', 'Voter', 'DL', 'PAN', 'Other'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('ID Proofs Type',
            style: AppTypography.labelSmall.copyWith(color: colors.mutedFg)),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: CompactDropdownFormField(
                prefixIcon: Icons.badge,
                hintText: 'Select proof type',
                filled: true,
                fillColor: colors.surface,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                value: proofTypes.contains(_selectedType) ? _selectedType : null,
                colors: colors,
                items: [
                  ...proofTypes.map(
                    (e) => CompactDropdownItem(value: e, label: e),
                  ),
                  const CompactDropdownItem(
                    value: 'add_new_prooftype',
                    label: 'Add new proof type...',
                    isAction: true,
                  ),
                ],
                onChanged: (val) {
                  if (val == 'add_new_prooftype') {
                    _showAddProofTypeDialog();
                  } else if (val != null) {
                    setState(() {
                      _selectedType = val;
                    });
                  }
                },
              ),
            ),
            if (_selectedType != null && _selectedType != 'add_new_prooftype' && proofTypes.contains(_selectedType)) ...[
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.edit, color: colors.primary, size: 20),
                onPressed: () => _showEditProofTypeDialog(_selectedType!),
                tooltip: 'Edit Proof Type',
              ),
              IconButton(
                icon: Icon(Icons.delete, color: colors.destructive, size: 20),
                onPressed: () => _showDeleteProofTypeDialog(_selectedType!),
                tooltip: 'Delete Proof Type',
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('ID Proofs',
            style:
                AppTypography.labelLarge.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: AppSpacing.sm),
        if (proofs.isEmpty)
          Text('No ID proofs uploaded.',
              style: AppTypography.bodySmall.copyWith(color: colors.mutedFg))
        else
          Column(
            children: proofs
                .map((p) => Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: colors.border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListTile(
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colors.muted,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                              p.document?.mimeType == 'application/pdf'
                                  ? Icons.picture_as_pdf
                                  : Icons.image,
                              color: colors.mutedFg),
                        ),
                        title: Text(p.document?.filename ?? p.type,
                            style: AppTypography.bodyMedium),
                        subtitle: Text(
                          p.document != null
                              ? '${(p.document!.sizeBytes / 1024).toStringAsFixed(1)} KB'
                              : '',
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.mutedFg),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(Icons.visibility,
                                  size: 20, color: colors.primary),
                              onPressed: () => _viewIdProof(p),
                              tooltip: 'View ID Proof',
                            ),
                            IconButton(
                              icon: Icon(Icons.delete,
                                  size: 20, color: colors.destructive),
                              onPressed: () =>
                                  widget.controller.removeIdProof(p.id),
                              tooltip: 'Remove ID Proof',
                            ),
                          ],
                        ),
                      ),
                    ))
                .toList(),
          ),
        const SizedBox(height: AppSpacing.md),
        if (proofs.length < 3)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openFilePicker,
              icon: const Icon(Icons.add_to_photos),
              label: const Text('Add ID Proof'),
            ),
          )
        else
          Text('Maximum 3 files allowed.',
              style: AppTypography.bodySmall.copyWith(color: colors.mutedFg)),
      ],
    );
  }
}

// ─── Full Screen Map Dialog with Search & Geocoding ────────────────
