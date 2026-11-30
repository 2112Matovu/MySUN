import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:mysun_app/core/network/uploads_service.dart';

/// Shared "Add Image" flow for every publishing form: choose camera or
/// gallery, upload, and return the resulting URL — or `null` if the user
/// cancelled or the upload failed (a snackbar already explains why).
Future<String?> pickAndUploadImage(BuildContext context, WidgetRef ref) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;

  final service = ref.read(uploadsServiceProvider);
  final file = await service.pickImage(source);
  if (file == null || !context.mounted) return null;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const Center(child: CircularProgressIndicator()),
  );

  try {
    final url = await service.upload(file);
    if (context.mounted) Navigator.pop(context);
    return url;
  } catch (e) {
    if (context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    return null;
  }
}

/// Multi-photo version for listings: "Take a photo" adds one, "Choose from
/// gallery" lets the publisher pick several at once. Uploads run one after
/// another; [onProgress] gets (done, total) so the form can show progress.
/// Returns the URLs that uploaded — a failed one is reported and skipped.
Future<List<String>> pickAndUploadImages(
  BuildContext context,
  WidgetRef ref, {
  int? limit,
  void Function(int done, int total)? onProgress,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Wrap(
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            subtitle: const Text('You can select several photos'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return const [];

  final service = ref.read(uploadsServiceProvider);
  final files = source == ImageSource.camera
      ? [if (await service.pickImage(source) case final f?) f]
      : await service.pickImages(limit: limit);
  if (files.isEmpty || !context.mounted) return const [];
  final picked = limit == null ? files : files.take(limit).toList();

  final urls = <String>[];
  var failed = 0;
  for (var i = 0; i < picked.length; i++) {
    onProgress?.call(i, picked.length);
    try {
      urls.add(await service.upload(picked[i]));
    } catch (_) {
      failed++;
    }
  }
  onProgress?.call(picked.length, picked.length);
  if (failed > 0 && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(failed == picked.length
          ? 'Upload failed. Check your connection and try again.'
          : '$failed of ${picked.length} photos failed to upload.'),
    ));
  }
  return urls;
}
