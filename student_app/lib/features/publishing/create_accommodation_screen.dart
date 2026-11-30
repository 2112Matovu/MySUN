import 'package:mysun_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/data/models/publisher_submission.dart';
import 'package:mysun_app/providers/accommodation_providers.dart';
import 'package:mysun_app/providers/auth_provider.dart';
import 'package:mysun_app/providers/publisher_provider.dart';
import 'package:mysun_app/providers/repositories.dart';
import 'package:mysun_app/widgets/image_upload_helper.dart';
import 'package:mysun_app/widgets/photo_viewer.dart';

/// Matches the backend's limit on `image_urls`.
const _maxPhotos = 30;

/// §4.4-style publisher form for the Accommodation service (§6, §6.4):
/// a labelled photo tour, room types with their own prices and vacancies,
/// amenities, who can stay, costs, rules and contacts.
///
/// Pass [draft] to resume an existing draft from the Drafts screen — saving
/// or publishing then updates that same record instead of creating a new one.
/// Pass [existing] to edit a live listing instead (owner only).
class CreateAccommodationScreen extends ConsumerStatefulWidget {
  const CreateAccommodationScreen({super.key, this.draft, this.existing});

  final PublisherSubmission? draft;
  final AccommodationListing? existing;

  @override
  ConsumerState<CreateAccommodationScreen> createState() =>
      _CreateAccommodationScreenState();
}

class _CreateAccommodationScreenState
    extends ConsumerState<CreateAccommodationScreen> {
  final _formKey = GlobalKey<FormState>();

  Map<String, dynamic>? get _form => widget.draft?.formData;
  AccommodationListing? get _existing => widget.existing;
  bool get _editing => _existing != null;

  late final _name = TextEditingController(
      text: _existing?.name ?? _form?['name'] as String?);
  late final _location = TextEditingController(
      text: _existing?.location ?? _form?['location'] as String?);
  late final _price = TextEditingController(
      text: _existing != null && _existing!.roomOptions.isEmpty
          ? '${_existing!.price}'
          : _form?['price'] as String?);
  late final _phone = TextEditingController(
      text: _existing?.contactPhone ?? _form?['phone'] as String?);
  late final _whatsapp = TextEditingController(
      text: _existing?.whatsappPhone ?? _form?['whatsapp'] as String?);
  late final _description = TextEditingController(
      text: _existing?.description ?? _form?['description'] as String?);
  late final _houseRules = TextEditingController(
      text: _existing?.houseRules ?? _form?['houseRules'] as String?);
  late final _distance = TextEditingController(
      text: _existing?.distanceKm?.toString() ?? _form?['distance'] as String?);
  late final _mapUrl = TextEditingController(
      text: _existing?.mapUrl ?? _form?['mapUrl'] as String?);
  late final _deposit = TextEditingController(
      text: _existing?.deposit?.toString() ?? _form?['deposit'] as String?);

  late AccommodationType _type = _existing?.type ??
      (_form?['type'] == null
          ? AccommodationType.hostel
          : AccommodationType.fromJson(_form!['type'] as String));
  late RoomSharingType _roomSharing = _existing?.roomSharing ??
      (_form?['roomSharing'] == null
          ? RoomSharingType.shared
          : RoomSharingType.fromJson(_form!['roomSharing'] as String));
  late GenderPolicy _gender = _existing?.genderPolicy ??
      GenderPolicy.fromJson(_form?['gender'] as String?);
  late bool _billsIncluded =
      _existing?.billsIncluded ?? _form?['billsIncluded'] as bool? ?? false;
  late bool _isAvailable =
      _existing?.isAvailable ?? _form?['isAvailable'] as bool? ?? true;

  late final List<String> _images = _existing != null
      ? [..._existing!.imageUrls]
      : (_form?['images'] as List<dynamic>?)?.cast<String>().toList() ?? [];
  late final List<PhotoLabel> _labels = _existing != null
      ? [for (var i = 0; i < _images.length; i++) _existing!.labelAt(i)]
      : [
          for (var i = 0; i < _images.length; i++)
            PhotoLabel.fromJson(
                (_form?['imageLabels'] as List<dynamic>?)?.elementAtOrNull(i)
                    as String?),
        ];
  late final Set<Amenity> _amenities = _existing != null
      ? {..._existing!.amenities}
      : (_form?['amenities'] as List<dynamic>? ?? const [])
          .map((a) => Amenity.fromJson(a as String))
          .whereType<Amenity>()
          .toSet();
  late final List<RoomOption> _rooms = _existing != null
      ? [..._existing!.roomOptions]
      : [
          for (final r in (_form?['rooms'] as List<dynamic>? ?? const []))
            RoomOption.fromJson(r as Map<String, dynamic>),
        ];

  bool _saving = false;

  /// (done, total) while photos upload; null otherwise.
  (int, int)? _upload;

  Map<String, dynamic> _buildFormData() => {
        'name': _name.text,
        'location': _location.text,
        'price': _price.text,
        'phone': _phone.text,
        'whatsapp': _whatsapp.text,
        'description': _description.text,
        'houseRules': _houseRules.text,
        'distance': _distance.text,
        'mapUrl': _mapUrl.text,
        'deposit': _deposit.text,
        'type': _type.toJson(),
        'roomSharing': _roomSharing.toJson(),
        'gender': _gender.toJson(),
        'billsIncluded': _billsIncluded,
        'isAvailable': _isAvailable,
        'images': _images,
        'imageLabels': _labels.map((l) => l.key).toList(),
        'amenities': _amenities.map((a) => a.key).toList(),
        'rooms': _rooms.map((r) => r.toJson()).toList(),
      };

  @override
  void dispose() {
    for (final c in [
      _name, _location, _price, _phone, _whatsapp, _description, //
      _houseRules, _distance, _mapUrl, _deposit,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addPhotos() async {
    final room = _maxPhotos - _images.length;
    if (room <= 0) return;
    final urls = await pickAndUploadImages(
      context,
      ref,
      limit: room,
      onProgress: (done, total) {
        if (mounted) setState(() => _upload = done < total ? (done, total) : null);
      },
    );
    if (!mounted) return;
    setState(() {
      _upload = null;
      for (final url in urls.take(_maxPhotos - _images.length)) {
        _images.add(url);
        // A first photo is usually the outside of the building.
        _labels.add(_images.length == 1 ? PhotoLabel.exterior : PhotoLabel.room);
      }
    });
  }

  void _movePhoto(int from, int to) {
    setState(() {
      _images.insert(to, _images.removeAt(from));
      _labels.insert(to, _labels.removeAt(from));
    });
  }

  Future<void> _editPhoto(int i) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => _PhotoActionsSheet(
        label: _labels[i],
        isCover: i == 0,
        canMoveLeft: i > 0,
        canMoveRight: i < _images.length - 1,
      ),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'view':
        openPhotoViewer(context, urls: _images, initialIndex: i);
      case 'cover':
        _movePhoto(i, 0);
      case 'left':
        _movePhoto(i, i - 1);
      case 'right':
        _movePhoto(i, i + 1);
      case 'remove':
        setState(() {
          _images.removeAt(i);
          _labels.removeAt(i);
        });
      default:
        if (action.startsWith('label:')) {
          setState(() => _labels[i] = PhotoLabel.fromJson(action.substring(6)));
        }
    }
  }

  Future<void> _editRoom([int? index]) async {
    final room = await showModalBottomSheet<RoomOption>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => _RoomSheet(
        initial: index == null ? null : _rooms[index],
        priceUnit: _type.priceUnit,
      ),
    );
    if (room == null || !mounted) return;
    setState(() {
      if (index == null) {
        _rooms.add(room);
      } else {
        _rooms[index] = room;
      }
      _roomSharing = _sharingFromRooms() ?? _roomSharing;
    });
  }

  /// With room types listed, "shared/private/both" follows from them.
  RoomSharingType? _sharingFromRooms() {
    if (_rooms.isEmpty) return null;
    final single = _rooms.any((r) => r.occupants == 1);
    final shared = _rooms.any((r) => r.occupants > 1);
    if (single && shared) return RoomSharingType.both;
    return single ? RoomSharingType.private : RoomSharingType.shared;
  }

  String? _optional(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  AccommodationListing _buildListing() {
    final user = ref.read(currentUserProvider);
    final cheapest = _rooms.isEmpty
        ? int.tryParse(_price.text.trim()) ?? 0
        : _rooms.map((r) => r.price).reduce((a, b) => a < b ? a : b);
    return AccommodationListing(
      id: _existing?.id ?? '',
      name: _name.text.trim(),
      type: _type,
      location: _location.text.trim(),
      price: cheapest,
      isGazetted: _existing?.isGazetted ?? false,
      roomSharing: _sharingFromRooms() ?? _roomSharing,
      contactPhone: _phone.text.trim(),
      whatsappPhone: _optional(_whatsapp),
      imageUrls: [..._images],
      imageLabels: [..._labels],
      description: _optional(_description),
      houseRules: _optional(_houseRules),
      publisherName: _existing?.publisherName ?? user.faculty ?? user.name,
      publisherId: _existing?.publisherId ?? user.id,
      isAvailable: _isAvailable,
      amenities: Amenity.values.where(_amenities.contains).toList(),
      roomOptions: [..._rooms],
      genderPolicy: _gender,
      distanceKm: double.tryParse(_distance.text.trim()),
      mapUrl: _optional(_mapUrl),
      billsIncluded: _billsIncluded,
      deposit: int.tryParse(_deposit.text.trim()),
    );
  }

  Future<void> _save({required bool submit}) async {
    if (submit && !_formKey.currentState!.validate()) return;
    if (!submit && _name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Give the listing a name before saving a draft')));
      return;
    }
    if (submit && _images.isEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Publish without photos?'),
          content: const Text(
              'Listings with clear photos of the rooms, bathroom and '
              'outside get far more calls. Add at least 5 if you can.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Add photos')),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Publish anyway')),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }
    setState(() => _saving = true);

    final repo = ref.read(accommodationRepositoryProvider);
    try {
      if (_editing) {
        await repo.update(_buildListing());
        ref.invalidate(accommodationProvider(_existing!.id));
        ref.invalidate(accommodationsProvider);
      } else if (submit) {
        final saved = await repo.create(_buildListing());
        await ref.read(publisherRepositoryProvider).publish(
              draftId: widget.draft?.id,
              type: SubmissionType.accommodation,
              title: _name.text.trim(),
              contentId: saved.id,
            );
        ref.invalidate(accommodationsProvider);
      } else {
        await ref.read(publisherRepositoryProvider).saveDraft(
              id: widget.draft?.id,
              type: SubmissionType.accommodation,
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
      content: Text(_editing
          ? 'Listing updated'
          : submit
              ? 'Listing published to Services > Accommodation'
              : 'Draft saved'),
    ));
    context.pop();
  }

  String? _required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const gap = SizedBox(height: 14);
    final busy = _saving || _upload != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Listing' : 'Add Accommodation Listing'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Section(
                title: 'Photos',
                subtitle: 'The first photo is the cover. Add the outside, '
                    'each room type, the bathroom and the kitchen — tap a '
                    'photo to say what it shows or move it.',
                child: _PhotoGrid(
                  images: _images,
                  labels: _labels,
                  upload: _upload,
                  onAdd: busy || _images.length >= _maxPhotos ? null : _addPhotos,
                  onTapPhoto: busy ? null : _editPhoto,
                ),
              ),
              _Section(
                title: 'The basics',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                          labelText: 'Hostel/Rental Name *'),
                      validator: _required,
                    ),
                    gap,
                    SegmentedButton<AccommodationType>(
                      segments: [
                        for (final t in AccommodationType.values)
                          ButtonSegment(
                            value: t,
                            label: Text(t.label),
                            icon: Icon(t == AccommodationType.hostel
                                ? Icons.apartment_outlined
                                : Icons.house_outlined),
                          ),
                      ],
                      selected: {_type},
                      onSelectionChanged: (s) =>
                          setState(() => _type = s.first),
                    ),
                    gap,
                    Text('Who can stay *', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final g in GenderPolicy.values)
                          ChoiceChip(
                            avatar: Icon(g.icon, size: 16),
                            label: Text(g.label),
                            selected: _gender == g,
                            onSelected: (_) => setState(() => _gender = g),
                          ),
                      ],
                    ),
                    gap,
                    const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.verified_user_outlined),
                      title: Text('University registration'),
                      subtitle: Text('University staff confirm gazetted status after checking the listing.'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Rooms available now'),
                      subtitle: const Text(
                          'Turn off when full. You can change this any time.'),
                      value: _isAvailable,
                      onChanged: (v) => setState(() => _isAvailable = v),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Location',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _location,
                      decoration: const InputDecoration(
                        labelText: 'Location *',
                        hintText: 'e.g. Arapai Road, behind the Main Gate',
                      ),
                      validator: _required,
                    ),
                    gap,
                    TextFormField(
                      controller: _distance,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Distance from campus',
                        suffixText: 'km',
                        hintText: 'e.g. 0.5',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final d = double.tryParse(v.trim());
                        if (d == null || d < 0 || d > 100) {
                          return 'Enter a distance between 0 and 100 km';
                        }
                        return null;
                      },
                    ),
                    gap,
                    TextFormField(
                      controller: _mapUrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Google Maps link',
                        hintText: 'Maps › Share › Copy link',
                        helperText:
                            'Optional. Lets students get directions to you.',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final uri = Uri.tryParse(v.trim());
                        return uri == null || !uri.hasScheme
                            ? 'Paste the full link, starting with https://'
                            : null;
                      },
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Rooms and prices',
                subtitle: 'Add each kind of room with its price per '
                    '${_type.priceUnit} and how many are free.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < _rooms.length; i++)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(_rooms[i].label),
                          subtitle: Text([
                            _rooms[i].occupantsLabel,
                            'UGX ${formatUgx(_rooms[i].price)}/${_type.priceUnitShort}',
                            if (_rooms[i].available != null)
                              '${_rooms[i].available} free',
                            if (_rooms[i].selfContained) 'Self-contained',
                          ].join(' · ')),
                          onTap: () => _editRoom(i),
                          trailing: IconButton(
                            tooltip: 'Remove room type',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => setState(() => _rooms.removeAt(i)),
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _editRoom(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add a room type'),
                    ),
                    if (_rooms.isEmpty) ...[
                      gap,
                      TextFormField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: InputDecoration(
                          labelText: 'Price per ${_type.priceUnit} (UGX) *',
                          prefixText: 'UGX ',
                          helperText: 'Or add room types above instead',
                        ),
                        validator: (v) {
                          if (_rooms.isNotEmpty) return null;
                          if (v == null || v.trim().isEmpty) return 'Required';
                          if (int.tryParse(v.trim()) == null) {
                            return 'Numbers only';
                          }
                          return null;
                        },
                      ),
                      gap,
                      Text('Room sharing *', style: theme.textTheme.labelLarge),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final r in RoomSharingType.values)
                            ChoiceChip(
                              label: Text(r.label),
                              selected: _roomSharing == r,
                              onSelected: (_) =>
                                  setState(() => _roomSharing = r),
                            ),
                        ],
                      ),
                    ],
                    gap,
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Water and electricity included'),
                      value: _billsIncluded,
                      onChanged: (v) => setState(() => _billsIncluded = v),
                    ),
                    TextFormField(
                      controller: _deposit,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Deposit / booking fee (UGX)',
                        prefixText: 'UGX ',
                        helperText: 'Optional',
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Amenities',
                subtitle: 'Only tick what is really there — students will '
                    'report listings that are not accurate.',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in Amenity.values)
                      FilterChip(
                        avatar: Icon(a.icon, size: 16),
                        label: Text(a.label),
                        selected: _amenities.contains(a),
                        onSelected: (on) => setState(() =>
                            on ? _amenities.add(a) : _amenities.remove(a)),
                      ),
                  ],
                ),
              ),
              _Section(
                title: 'Description and rules',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _description,
                      minLines: 3,
                      maxLines: 8,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'What makes this place good for students?',
                        alignLabelWithHint: true,
                      ),
                    ),
                    gap,
                    TextFormField(
                      controller: _houseRules,
                      minLines: 2,
                      maxLines: 6,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'House rules',
                        hintText: 'One per line, e.g.\nGate closes at 11 pm\n'
                            'No cooking in rooms',
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Contact',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration:
                          const InputDecoration(labelText: 'Contact phone *'),
                      validator: _required,
                    ),
                    gap,
                    TextFormField(
                      controller: _whatsapp,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'WhatsApp number',
                        helperText: 'Optional. Students can message you directly.',
                        suffixIcon: TextButton(
                          onPressed: () => _whatsapp.text = _phone.text,
                          child: const Text('Same as phone'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!_editing) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy ? null : () => _save(submit: false),
                        child: const Text('Save Draft'),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: busy ? null : () => _save(submit: true),
                      child: _saving
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: theme.colorScheme.onPrimary),
                            )
                          : Text(_editing ? 'Save Changes' : 'Publish Listing'),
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

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.images,
    required this.labels,
    required this.upload,
    required this.onAdd,
    required this.onTapPhoto,
  });

  final List<String> images;
  final List<PhotoLabel> labels;
  final (int, int)? upload;
  final VoidCallback? onAdd;
  final ValueChanged<int>? onTapPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tiles = <Widget>[
      for (var i = 0; i < images.length; i++)
        GestureDetector(
          onTap: onTapPhoto == null ? null : () => onTapPhoto!(i),
          child: Semantics(
            button: true,
            label: 'Photo ${i + 1}, ${labels[i].label}. Edit',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    images[i],
                    fit: BoxFit.cover,
                    errorBuilder: (context, _, __) => ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                  if (i == 0)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: _Tag('Cover', color: theme.colorScheme.primary,
                          onColor: theme.colorScheme.onPrimary),
                    ),
                  Positioned(
                    left: 6,
                    right: 6,
                    bottom: 6,
                    child: _Tag(labels[i].label,
                        color: AppColors.imageScrim, onColor: AppColors.onImage),
                  ),
                ],
              ),
            ),
          ),
        ),
      InkWell(
        onTap: onAdd,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: upload != null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(height: 8),
                    Text('${upload!.$1}/${upload!.$2}',
                        style: theme.textTheme.labelSmall),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_a_photo_outlined),
                    const SizedBox(height: 6),
                    Text(
                      images.length >= _maxPhotos ? 'Max $_maxPhotos' : 'Add photos',
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: tiles,
        ),
        const SizedBox(height: 6),
        Text('${images.length} of $_maxPhotos photos',
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.color, required this.onColor});
  final String text;
  final Color color;
  final Color onColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
            color: onColor, fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Pops with 'view', 'cover', 'left', 'right', 'remove' or 'label:<key>'.
class _PhotoActionsSheet extends StatelessWidget {
  const _PhotoActionsSheet({
    required this.label,
    required this.isCover,
    required this.canMoveLeft,
    required this.canMoveRight,
  });

  final PhotoLabel label;
  final bool isCover;
  final bool canMoveLeft;
  final bool canMoveRight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('What does this photo show?',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in PhotoLabel.values)
                  ChoiceChip(
                    avatar: Icon(l.icon, size: 16),
                    label: Text(l.label),
                    selected: l == label,
                    onSelected: (_) => Navigator.pop(context, 'label:${l.key}'),
                  ),
              ],
            ),
            const Divider(height: 28),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.fullscreen),
              title: const Text('View photo'),
              onTap: () => Navigator.pop(context, 'view'),
            ),
            if (!isCover)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.star_outline),
                title: const Text('Make cover photo'),
                onTap: () => Navigator.pop(context, 'cover'),
              ),
            if (canMoveLeft)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.arrow_back),
                title: const Text('Move earlier'),
                onTap: () => Navigator.pop(context, 'left'),
              ),
            if (canMoveRight)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.arrow_forward),
                title: const Text('Move later'),
                onTap: () => Navigator.pop(context, 'right'),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.delete_outline, color: theme.colorScheme.error),
              title: Text('Remove photo',
                  style: TextStyle(color: theme.colorScheme.error)),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomSheet extends StatefulWidget {
  const _RoomSheet({required this.initial, required this.priceUnit});
  final RoomOption? initial;
  final String priceUnit;

  @override
  State<_RoomSheet> createState() => _RoomSheetState();
}

class _RoomSheetState extends State<_RoomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _label =
      TextEditingController(text: widget.initial?.label ?? 'Single room');
  late final _price =
      TextEditingController(text: widget.initial?.price.toString());
  late final _available =
      TextEditingController(text: widget.initial?.available?.toString());
  late int _occupants = widget.initial?.occupants ?? 1;
  late bool _selfContained = widget.initial?.selfContained ?? false;

  static const _suggestions = {
    1: 'Single room',
    2: 'Double room',
    3: 'Triple room',
    4: 'Four-person room',
  };

  @override
  void dispose() {
    _label.dispose();
    _price.dispose();
    _available.dispose();
    super.dispose();
  }

  void _setOccupants(int n) {
    setState(() {
      // Keep the name in step unless the publisher typed their own.
      if (_label.text.isEmpty || _suggestions.containsValue(_label.text)) {
        _label.text = _suggestions[n] ?? '$n-person room';
      }
      _occupants = n;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.initial == null ? 'Add a room type' : 'Edit room type',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Text('People per room', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in [1, 2, 3, 4, 5, 6])
                    ChoiceChip(
                      label: Text('$n'),
                      selected: _occupants == n,
                      onSelected: (_) => _setOccupants(n),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _label,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 60,
                decoration: const InputDecoration(
                    labelText: 'Name *', hintText: 'e.g. Double room'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Price per ${widget.priceUnit} (UGX) *',
                  prefixText: 'UGX ',
                  helperText: _occupants > 1 ? 'Price for one person' : null,
                ),
                validator: (v) =>
                    int.tryParse(v?.trim() ?? '') == null ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _available,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Rooms of this kind still free',
                  helperText: 'Optional. Enter 0 when this kind is full.',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Self-contained'),
                subtitle: const Text('Own bathroom inside the room'),
                value: _selfContained,
                onChanged: (v) => setState(() => _selfContained = v),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    RoomOption(
                      label: _label.text.trim(),
                      occupants: _occupants,
                      price: int.parse(_price.text.trim()),
                      available: int.tryParse(_available.text.trim()),
                      selfContained: _selfContained,
                    ),
                  );
                },
                child: const Text('Save room type'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
