import 'package:mysun_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mysun_app/data/models/publisher_submission.dart';
import 'package:mysun_app/data/models/transport_provider.dart';
import 'package:mysun_app/providers/publisher_provider.dart';
import 'package:mysun_app/providers/repositories.dart';
import 'package:mysun_app/providers/transport_providers.dart';
import 'package:mysun_app/widgets/image_upload_helper.dart';

/// Publisher-only "add a transport provider" flow — the Transport
/// equivalent of Create Accommodation. A published provider is inserted at
/// the top of [TransportRepository.providers] and renders through the same
/// `TransportCard` as every seeded entry, unverified until an admin reviews
/// it (§4.4-style pattern, extended from announcements/events to Transport).
///
/// Boda-only for now, matching the rest of the Transport service. Pass
/// [draft] to resume an existing draft from the Drafts screen.
class CreateTransportProviderScreen extends ConsumerStatefulWidget {
  const CreateTransportProviderScreen({super.key, this.draft});

  final PublisherSubmission? draft;

  @override
  ConsumerState<CreateTransportProviderScreen> createState() =>
      _CreateTransportProviderScreenState();
}

class _CreateTransportProviderScreenState
    extends ConsumerState<CreateTransportProviderScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: _form?['name'] as String?);
  late final _phone = TextEditingController(text: _form?['phone'] as String?);
  late final _contactPerson =
      TextEditingController(text: _form?['contactPerson'] as String?);
  late final _operatingHours =
      TextEditingController(text: _form?['operatingHours'] as String?);
  late final _serviceAreas =
      TextEditingController(text: _form?['serviceAreas'] as String?);
  late String? _imageUrl = _form?['imageUrl'] as String?;
  bool _saving = false;
  bool _uploadingImage = false;

  Map<String, dynamic>? get _form => widget.draft?.formData;

  Map<String, dynamic> _buildFormData() => {
        'name': _name.text,
        'phone': _phone.text,
        'contactPerson': _contactPerson.text,
        'operatingHours': _operatingHours.text,
        'serviceAreas': _serviceAreas.text,
        'imageUrl': _imageUrl,
      };

  Future<void> _pickImage() async {
    setState(() => _uploadingImage = true);
    final url = await pickAndUploadImage(context, ref);
    if (!mounted) return;
    setState(() {
      _uploadingImage = false;
      if (url != null) _imageUrl = url;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _contactPerson.dispose();
    _operatingHours.dispose();
    _serviceAreas.dispose();
    super.dispose();
  }

  Future<void> _save({required bool submit}) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      if (submit) {
        final areas = _serviceAreas.text
            .split(',')
            .map((a) => a.trim())
            .where((a) => a.isNotEmpty)
            .toList();
        final saved = await ref.read(transportRepositoryProvider).create(
              TransportProvider(
                id: '',
                name: _name.text.trim(),
                phoneNumber: _phone.text.trim(),
                serviceType: 'boda',
                contactPerson: _contactPerson.text.trim().isEmpty
                    ? null
                    : _contactPerson.text.trim(),
                operatingHours: _operatingHours.text.trim().isEmpty
                    ? null
                    : _operatingHours.text.trim(),
                serviceAreas: areas,
                imageUrl: _imageUrl,
              ),
            );
        await ref.read(publisherRepositoryProvider).publish(
              draftId: widget.draft?.id,
              type: SubmissionType.transport,
              title: _name.text.trim(),
              contentId: saved.id,
            );
        ref.invalidate(transportProvidersProvider);
      } else {
        await ref.read(publisherRepositoryProvider).saveDraft(
              id: widget.draft?.id,
              type: SubmissionType.transport,
              title: _name.text.trim(),
              formData: _buildFormData(),
            );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return;
    }
    ref.invalidate(publisherSubmissionsProvider);
    ref.invalidate(publisherDraftsProvider);

    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(submit
          ? 'Provider published to Services > Transport'
          : 'Draft saved'),
    ));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Boda Rider')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Provider Name *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _contactPerson,
                decoration: const InputDecoration(labelText: 'Contact Person'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _operatingHours,
                decoration: const InputDecoration(
                  labelText: 'Operating Hours',
                  hintText: 'e.g. 6:00 AM - 9:00 PM',
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _serviceAreas,
                decoration: const InputDecoration(
                  labelText: 'Service Areas',
                  hintText: 'Comma-separated, e.g. Main Campus, Soroti Town',
                ),
              ),
              const SizedBox(height: 14),
              if (_imageUrl != null) ...[
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Image.network(_imageUrl!, fit: BoxFit.cover),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                            backgroundColor: AppColors.imageScrim),
                        onPressed: () => setState(() => _imageUrl = null),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              OutlinedButton.icon(
                onPressed: _uploadingImage ? null : _pickImage,
                icon: _uploadingImage
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_photo_alternate_outlined),
                label: Text(_imageUrl == null ? 'Add Photo' : 'Replace Photo'),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : () => _save(submit: false),
                      child: const Text('Save Draft'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : () => _save(submit: true),
                      child: _saving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color:
                                      Theme.of(context).colorScheme.onPrimary),
                            )
                          : const Text('Publish Provider'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
