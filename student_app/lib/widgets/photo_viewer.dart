import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:mysun_app/core/theme/app_colors.dart';

/// Opens [urls] full screen at [initialIndex]: swipe between photos, pinch or
/// double-tap to zoom, the whole photo shown uncropped. [captions] (same
/// length as [urls], optional) label each one, e.g. "Bathrooms".
Future<void> openPhotoViewer(
  BuildContext context, {
  required List<String> urls,
  List<String>? captions,
  int initialIndex = 0,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (context, _, __) => PhotoViewer(
        urls: urls,
        captions: captions,
        initialIndex: initialIndex,
      ),
      transitionsBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class PhotoViewer extends StatefulWidget {
  const PhotoViewer({
    super.key,
    required this.urls,
    this.captions,
    this.initialIndex = 0,
  });

  final List<String> urls;
  final List<String>? captions;
  final int initialIndex;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  /// Paging is turned off while a photo is zoomed so panning around it
  /// doesn't flip to the next one.
  bool _zoomed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = _index + delta;
    if (next < 0 || next >= widget.urls.length) return;
    _controller.animateToPage(next,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.captions != null && _index < widget.captions!.length
        ? widget.captions![_index]
        : null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            PageView.builder(
              controller: _controller,
              physics: _zoomed
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: widget.urls.length,
              onPageChanged: (i) => setState(() {
                _index = i;
                _zoomed = false;
              }),
              itemBuilder: (context, i) => _ZoomablePhoto(
                url: widget.urls[i],
                onZoomChanged: (z) {
                  if (z != _zoomed) setState(() => _zoomed = z);
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: AppColors.onImage),
                    ),
                    const Spacer(),
                    if (widget.urls.length > 1)
                      _Pill('${_index + 1} / ${widget.urls.length}'),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
            ),
            if (caption != null || widget.urls.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    child: Row(
                      children: [
                        if (widget.urls.length > 1)
                          IconButton(
                            tooltip: 'Previous photo',
                            onPressed: _index > 0 ? () => _go(-1) : null,
                            icon: const Icon(Icons.chevron_left),
                            color: AppColors.onImage,
                            disabledColor:
                                AppColors.onImage.withValues(alpha: 0.3),
                          ),
                        Expanded(
                          child: caption == null
                              ? const SizedBox.shrink()
                              : Center(child: _Pill(caption)),
                        ),
                        if (widget.urls.length > 1)
                          IconButton(
                            tooltip: 'Next photo',
                            onPressed: _index < widget.urls.length - 1
                                ? () => _go(1)
                                : null,
                            icon: const Icon(Icons.chevron_right),
                            color: AppColors.onImage,
                            disabledColor:
                                AppColors.onImage.withValues(alpha: 0.3),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({required this.url, required this.onZoomChanged});
  final String url;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _transform = TransformationController();
  TapDownDetails? _doubleTap;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1.01);
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      _transform.value = Matrix4.identity();
      return;
    }
    final p = _doubleTap?.localPosition ?? Offset.zero;
    const scale = 2.5;
    _transform.value = Matrix4.identity()
      ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _doubleTap = d,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 5,
        child: SizedBox.expand(
          child: Image.network(
            widget.url,
            fit: BoxFit.contain,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(
                    child: CircularProgressIndicator(color: AppColors.onImage),
                  ),
            errorBuilder: (context, _, __) => const Center(
              child: Icon(Icons.broken_image_outlined,
                  color: AppColors.onImage, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.imageScrim,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
            color: AppColors.onImage, fontWeight: FontWeight.w600),
      ),
    );
  }
}
