import 'package:flutter/material.dart';

import 'package:mysun_app/data/models/accommodation_listing.dart';
import 'package:mysun_app/widgets/network_image_box.dart';
import 'package:mysun_app/widgets/photo_viewer.dart';

/// "Show all photos": the listing's photos grouped by what they show
/// (outside, rooms, bathrooms...) with jump chips at the top, the way
/// housing sites present a photo tour. Tapping a photo opens it full screen.
class AccommodationPhotosScreen extends StatefulWidget {
  const AccommodationPhotosScreen({super.key, required this.listing});

  final AccommodationListing listing;

  static Future<void> open(BuildContext context, AccommodationListing listing) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AccommodationPhotosScreen(listing: listing),
      ));

  @override
  State<AccommodationPhotosScreen> createState() =>
      _AccommodationPhotosScreenState();
}

class _AccommodationPhotosScreenState extends State<AccommodationPhotosScreen> {
  final Map<PhotoLabel, GlobalKey> _sectionKeys = {};

  /// Photo indexes per label, in tour order; empty labels left out.
  late final Map<PhotoLabel, List<int>> _groups = {
    for (final label in PhotoLabel.values)
      if (_indexesFor(label).isNotEmpty) label: _indexesFor(label),
  };

  List<int> _indexesFor(PhotoLabel label) => [
        for (var i = 0; i < widget.listing.imageUrls.length; i++)
          if (widget.listing.labelAt(i) == label) i,
      ];

  void _open(int index) => openPhotoViewer(
        context,
        urls: widget.listing.imageUrls,
        captions: [
          for (var i = 0; i < widget.listing.imageUrls.length; i++)
            widget.listing.labelAt(i).label,
        ],
        initialIndex: index,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final urls = widget.listing.imageUrls;
    return Scaffold(
      appBar: AppBar(
        title: Text('${urls.length} photos'),
        bottom: _groups.length < 2
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    children: [
                      for (final entry in _groups.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Icon(entry.key.icon, size: 16),
                            label: Text(
                                '${entry.key.label} (${entry.value.length})'),
                            onPressed: () {
                              final ctx = _sectionKeys[entry.key]?.currentContext;
                              if (ctx != null) {
                                Scrollable.ensureVisible(ctx,
                                    duration: const Duration(milliseconds: 300));
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in _groups.entries) ...[
              Padding(
                key: _sectionKeys.putIfAbsent(entry.key, GlobalKey.new),
                padding: const EdgeInsets.only(top: 12, bottom: 10),
                child: Row(
                  children: [
                    Icon(entry.key.icon,
                        size: 20, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text(entry.key.label,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              _Mosaic(indexes: entry.value, urls: urls, onTap: _open),
            ],
          ],
        ),
      ),
    );
  }
}

/// One large photo, then pairs — reads better than a uniform grid and gives
/// the first photo of each group room to breathe.
class _Mosaic extends StatelessWidget {
  const _Mosaic({required this.indexes, required this.urls, required this.onTap});

  final List<int> indexes;
  final List<String> urls;
  final ValueChanged<int> onTap;

  Widget _tile(int i, {double aspect = 4 / 3}) => GestureDetector(
        onTap: () => onTap(i),
        child: Semantics(
          button: true,
          label: 'Photo ${i + 1}, open full screen',
          child: NetworkImageBox(
            url: urls[i],
            category: 'Administration',
            aspectRatio: aspect,
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final rest = indexes.skip(1).toList();
    return Column(
      children: [
        _tile(indexes.first, aspect: 16 / 10),
        for (var r = 0; r < rest.length; r += 2)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(child: _tile(rest[r])),
                const SizedBox(width: 8),
                Expanded(
                  child: r + 1 < rest.length
                      ? _tile(rest[r + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
