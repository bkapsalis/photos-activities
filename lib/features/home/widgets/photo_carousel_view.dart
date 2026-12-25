import 'dart:math' as math;

import 'package:carousel_slider/carousel_slider.dart'
    show
        CarouselOptions,
        CarouselPageChangedReason,
        CarouselSlider,
        CarouselSliderController;
import 'package:flutter/material.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/carousel_selection.dart';
import '../../../core/utils/photo_labels.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/widgets/like_button.dart';
import '../../../core/widgets/shared_widgets.dart';
import 'carousel_momentum_physics.dart';
import 'full_screen_photo_view.dart';

/// The carousel layout: a strip of thumbnails, with whichever one is centred
/// shown large beneath it at its own proportions. The large photo can also be
/// swiped sideways to the next or previous one.
///
/// Either the large photo shrinks to fit the space under the strip, or, with
/// [scrollsAsPage], the whole carousel scrolls as one page and the photo is
/// shown at the full width.
///
/// Takes the same already-filtered, already-sorted list the grid does, so the
/// two layouts can never disagree about which photos a tab contains.
///
/// The selection lives in a [ValueNotifier] rather than in `setState`.
/// carousel_slider rebuilds its PageController on every rebuild of the
/// slider, so the slider is kept out of the rebuild that a new selection
/// causes: only the thumbnail borders and the large photo listen.
class PhotoCarouselView extends StatefulWidget {
  final List<PhotoPost> photos;
  final Function(String photoId)? onPhotoTap;
  final double horizontalPadding;

  /// Scroll the strip, caption and large photo as one page, with the photo
  /// at the full width and its own proportions, instead of shrinking the
  /// photo to fit beneath them. For a phone, where fitting left it barely
  /// bigger than a thumbnail. Never taller than the carousel's space, so the
  /// whole photo can be seen at once.
  final bool scrollsAsPage;

  /// The photo to centre on — the one the reader was on when they asked to
  /// come back to this tab — instead of the tab's first photo. Ignored if it
  /// is not in [photos].
  final String? focusPhotoId;

  /// Changes with each new focus request, so a carousel that is already
  /// showing still moves to [focusPhotoId], even when it is the same photo
  /// as last time.
  final int focusRequest;

  const PhotoCarouselView({
    super.key,
    required this.photos,
    this.onPhotoTap,
    this.horizontalPadding = 16,
    this.scrollsAsPage = false,
    this.focusPhotoId,
    this.focusRequest = 0,
  });

  @override
  State<PhotoCarouselView> createState() => _PhotoCarouselViewState();
}

class _PhotoCarouselViewState extends State<PhotoCarouselView> {
  final _slider = CarouselSliderController();
  final _selected = ValueNotifier<int>(0);
  String? _selectedId;

  /// The thumbnail a tap, or a swipe of the large photo, is currently
  /// sliding to the centre, if any.
  int? _tapTarget;

  /// Whether the large photo was last changed by swiping it. See
  /// [_LargePhoto.keepPreviousWhileLoading].
  bool _swiped = false;

  static const _gap = 10.0;

  /// Space under the large photo.
  static const _bottomGap = 16.0;

  @override
  void initState() {
    super.initState();
    // Start on the requested photo when there is one; the slider opens on
    // _selected's index, so nothing has to move afterwards.
    _selectedId =
        widget.focusPhotoId ??
        (widget.photos.isEmpty ? null : widget.photos.first.id);
    _select(resolveCarouselSelection(widget.photos, _selectedId));
  }

  @override
  void didUpdateWidget(PhotoCarouselView old) {
    super.didUpdateWidget(old);
    final refocus =
        widget.focusRequest != old.focusRequest && widget.focusPhotoId != null;
    if (identical(old.photos, widget.photos) && !refocus) return;
    if (refocus) _selectedId = widget.focusPhotoId;

    final previous = _selected.value;
    final index = resolveCarouselSelection(widget.photos, _selectedId);
    _select(index);
    // Only move the strip when the selected photo actually changed position;
    // a re-emitted list with the same order must not interrupt a swipe.
    if (index != previous) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _slider.ready) _slider.jumpToPage(index);
      });
    }
  }

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  void _select(int index, {bool swiped = false}) {
    _swiped = swiped;
    _selected.value = index;
    _selectedId = widget.photos.isEmpty ? null : widget.photos[index].id;
  }

  void _onPageChanged(int index, CarouselPageChangedReason _) {
    // A tap or swipe has already chosen its photo before the strip starts
    // moving, so
    // the pages it passes on the way are skipped — following them would
    // flash each one through the large view.
    //
    // This deliberately ignores carousel_slider's own reason argument. It
    // only reports "manual" after a finger or mouse button presses on the
    // strip; trackpad and mouse-wheel scrolling on web never press, so they
    // arrive labelled "controller" and were being dropped, leaving the large
    // photo stuck while the strip scrolled.
    final target = _tapTarget;
    if (target != null) {
      if (index == target) _tapTarget = null;
      return;
    }
    _select(index);
  }

  /// Shows photo [index] large straight away and slides its thumbnail to the
  /// centre: for a tap on a thumbnail, or a swipe of the large photo.
  Future<void> _goTo(int index, {bool swiped = false}) async {
    if (index == _selected.value) return;
    _select(index, swiped: swiped);
    _tapTarget = index;
    await _slider.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
    // Also covers an animation cut short by a drag or scroll, which never
    // reaches the target page.
    if (_tapTarget == index) _tapTarget = null;
  }

  void _step(int delta) => _goTo(_selected.value + delta, swiped: true);

  /// Thumbnail edge length. Fixed sizes rather than a fraction of the width,
  /// so a wide desktop window gets more thumbnails, not enormous ones.
  static double _thumbSizeFor(double width) => width >= 900
      ? 104
      : width >= 560
      ? 92
      : 76;

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    if (photos.isEmpty) return const SizedBox.shrink();
    final pad = widget.horizontalPadding;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stripWidth = constraints.maxWidth - pad * 2;
        final thumb = _thumbSizeFor(stripWidth);
        final fraction = ((thumb + _gap) / stripWidth).clamp(0.05, 1.0);

        final strip = Padding(
          padding: EdgeInsets.symmetric(horizontal: pad),
          child: SizedBox(
            height: thumb,
            child: CarouselSlider.builder(
              // carousel_slider reads its viewport fraction once, so a
              // window resize needs a fresh slider. It starts on the
              // photo already selected, so nothing visibly jumps.
              key: ValueKey(fraction.toStringAsFixed(4)),
              carouselController: _slider,
              itemCount: photos.length,
              options: CarouselOptions(
                height: thumb,
                viewportFraction: fraction,
                initialPage: _selected.value,
                enableInfiniteScroll: false,
                // A flick coasts and slows before settling on a
                // thumbnail, instead of moving exactly one.
                pageSnapping: false,
                scrollPhysics: const CarouselMomentumPhysics(),
                // The package's enlargeCenterPage shrinks each item more
                // the further it sits from the centre — made for two or
                // three big slides, it turns a strip of a dozen
                // thumbnails into dots. The highlight is done in
                // _Thumbnail instead, so the rest stay one even size.
                enlargeCenterPage: false,
                onPageChanged: _onPageChanged,
              ),
              itemBuilder: (context, index, _) => _Thumbnail(
                photo: photos[index],
                index: index,
                selected: _selected,
                size: thumb,
                gap: _gap,
                onTap: () => _goTo(index),
              ),
            ),
          ),
        );

        if (!widget.scrollsAsPage) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              strip,
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: _selected,
                  builder: (context, selected, _) {
                    final index = selected.clamp(0, photos.length - 1);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _caption(index),
                        Expanded(child: _largePhoto(index)),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        }

        final photoWidth = constraints.maxWidth - pad * 2;
        return SingleChildScrollView(
          key: const ValueKey('carousel-page'),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              strip,
              ValueListenableBuilder<int>(
                valueListenable: _selected,
                builder: (context, selected, _) {
                  final index = selected.clamp(0, photos.length - 1);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _caption(index),
                      _PhotoProportions(
                        photo: photos[index],
                        builder: (context, ratio) {
                          var height = photoWidth / ratio;
                          // Scrolled down, the whole photo fits on screen.
                          if (constraints.hasBoundedHeight) {
                            height = math.min(
                              height,
                              math.max(constraints.maxHeight - _bottomGap, 120),
                            );
                          }
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            curve: Curves.easeOut,
                            height: height + _bottomGap,
                            child: _largePhoto(index),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _caption(int index) {
    final photo = widget.photos[index];
    return _Caption(
      photo: photo,
      position: index + 1,
      total: widget.photos.length,
      horizontalPadding: widget.horizontalPadding,
      onDetails: widget.onPhotoTap == null
          ? null
          : () => widget.onPhotoTap!(photo.id),
    );
  }

  Widget _largePhoto(int index) {
    final photos = widget.photos;
    final pad = widget.horizontalPadding;
    return _SwipeBetween(
      previous: index > 0 ? photos[index - 1] : null,
      next: index < photos.length - 1 ? photos[index + 1] : null,
      onStep: _step,
      padding: EdgeInsets.fromLTRB(pad, 0, pad, _bottomGap),
      child: _LargePhoto(
        photo: photos[index],
        keepPreviousWhileLoading: !_swiped,
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final PhotoPost photo;
  final int index;
  final ValueNotifier<int> selected;
  final double size;
  final double gap;
  final VoidCallback onTap;

  const _Thumbnail({
    required this.photo,
    required this.index,
    required this.selected,
    required this.size,
    required this.gap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final decodeWidth = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: AppNetworkImage(
        photo.imageUrl,
        fit: BoxFit.cover,
        decodeWidth: decodeWidth,
      ),
    );

    return ValueListenableBuilder<int>(
      valueListenable: selected,
      child: image,
      builder: (context, selectedIndex, image) {
        final isSelected = selectedIndex == index;
        return Semantics(
          button: true,
          selected: isSelected,
          label: 'Photo ${index + 1}, ${photo.location.name}',
          child: GestureDetector(
            key: ValueKey('carousel-thumb-${photo.id}'),
            onTap: onTap,
            // Selected: full size with a coloured frame. The rest sit a
            // little smaller and dimmer, so the choice reads at a glance.
            child: AnimatedScale(
              scale: isSelected ? 1 : 0.86,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: AnimatedOpacity(
                opacity: isSelected ? 1 : 0.8,
                duration: const Duration(milliseconds: 200),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: EdgeInsets.symmetric(horizontal: gap / 2),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: isSelected ? AppColors.primary : Colors.transparent,
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.35),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                  child: AspectRatio(aspectRatio: 1, child: image),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Caption extends StatelessWidget {
  final PhotoPost photo;
  final int position;
  final int total;
  final double horizontalPadding;
  final VoidCallback? onDetails;

  const _Caption({
    required this.photo,
    required this.position,
    required this.total,
    required this.horizontalPadding,
    this.onDetails,
  });

  static const linkLabel = 'Image Comments and Directions';

  @override
  Widget build(BuildContext context) {
    // The grid opens a photo's page on tap; here a tap on the photo goes full
    // screen instead, so its page — comments, likes and directions — needs a
    // way in of its own.
    final link = onDetails == null
        ? null
        : OutlinedButton.icon(
            onPressed: onDetails,
            icon: const Icon(Icons.forum_outlined, size: 18),
            label: const Text(linkLabel),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          );

    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 12, horizontalPadding, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final info = _info();
          // Beside the info on a wide screen; on a phone the label would
          // squeeze the place name to nothing, so it gets a line of its own.
          if (link == null) return info;
          if (constraints.maxWidth >= 560) {
            return Row(
              children: [
                Expanded(child: info),
                const SizedBox(width: 4),
                link,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [info, link],
          );
        },
      ),
    );
  }

  Widget _info() {
    return Row(
      children: [
        UserAvatar(
          initials: photo.user.initials,
          color: photo.user.avatarColor,
          size: 30,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The place and the day the photo was taken, as on the photo
              // page. A long name gives way so the date always shows.
              Row(
                children: [
                  Flexible(
                    child: Text(
                      photo.location.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (photo.metadata.takenAt case final takenAt?)
                    Text(
                      ' · ${takenOnLabel(takenAt)}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
              Text(
                '${photo.user.name} · $position of $total',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        LikeButton(photoId: photo.id, count: photo.heartCount),
      ],
    );
  }
}

class _LargePhoto extends StatelessWidget {
  final PhotoPost photo;

  /// On while the strip moves the selection, so the photo it leaves stays up
  /// until the next has loaded. Off after a swipe: the new photo has then
  /// already slid into place beside the old one, and the package fades the
  /// old one out on top of it even when the new one is ready, which would
  /// leave a ghost of the photo just swiped away.
  final bool keepPreviousWhileLoading;

  const _LargePhoto({
    required this.photo,
    required this.keepPreviousWhileLoading,
  });

  @override
  Widget build(BuildContext context) {
    // Deliberately not keyed by photo: the same image widget is reused as
    // the selection changes, so while the strip glides past photos the
    // previous one stays up until the next has loaded, instead of a grey
    // placeholder flashing between every one.
    return TapToEnlarge(
      photo: photo,
      sharedTag: FullScreenPhotoView.heroTag(photo.id),
      // contain, never cover: the whole photo at its own proportions,
      // letterboxed by whatever space is left over.
      child: AppNetworkImage(
        photo.imageUrl,
        fit: BoxFit.contain,
        keepPreviousWhileLoading: keepPreviousWhileLoading,
      ),
    );
  }
}

/// Lets the large photo be swiped sideways to the next or previous one.
///
/// The photo follows the finger with its neighbour coming in beside it, as
/// in a pager. A drag past a fifth of the width, or a flick, moves on and
/// [onStep] makes the neighbour the selected photo; a shorter one springs
/// back. At the first or last photo it gives only a little and springs back,
/// so it is plain there is nothing further that way.
///
/// Built by hand rather than as a PageView so the large photo stays the one
/// image widget whose picture changes in place, which is what lets the strip
/// glide through photos without a placeholder flashing between each.
class _SwipeBetween extends StatefulWidget {
  final PhotoPost? previous;
  final PhotoPost? next;

  /// Called with 1 to move to [next], -1 for [previous].
  final ValueChanged<int> onStep;
  final EdgeInsets padding;

  /// The selected photo.
  final Widget child;

  const _SwipeBetween({
    required this.previous,
    required this.next,
    required this.onStep,
    required this.padding,
    required this.child,
  });

  @override
  State<_SwipeBetween> createState() => _SwipeBetweenState();
}

class _SwipeBetweenState extends State<_SwipeBetween>
    with SingleTickerProviderStateMixin {
  /// How far the photo is dragged sideways; negative is towards [next].
  late final _offset = AnimationController.unbounded(vsync: this);
  double _width = 0;

  static const _flingVelocity = 300.0;
  static const _settle = Duration(milliseconds: 250);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final delta = details.primaryDelta!;
    final dx = _offset.value + delta;
    final open = dx < 0 ? widget.next != null : widget.previous != null;
    // Past either end it moves a third as far as the finger.
    _offset.value = open ? dx : _offset.value + delta / 3;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final dx = _offset.value;
    // A flick goes the way it was flicked; a slow drag by how far it got.
    final step = velocity.abs() >= _flingVelocity
        ? (velocity < 0 ? 1 : -1)
        : dx.abs() >= _width / 5
        ? (dx < 0 ? 1 : -1)
        : 0;
    final neighbour = step > 0
        ? widget.next
        : step < 0
        ? widget.previous
        : null;
    if (neighbour != null) {
      // The neighbour becomes the selected photo right where it is, and the
      // old one its neighbour on the other side, so nothing visibly moves;
      // then both slide the rest of the way. The caption and the strip
      // follow at once rather than after the slide.
      widget.onStep(step);
      _offset.value = dx + step * _width;
    }
    _settleBack();
  }

  void _settleBack() =>
      _offset.animateTo(0, duration: _settle, curve: Curves.easeOutCubic);

  Widget _place(double dx, Widget child) => Transform.translate(
    offset: Offset(dx, 0),
    child: Padding(padding: widget.padding, child: child),
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth;
        return GestureDetector(
          // opaque: a swipe that starts in the margin around the photo counts.
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => _offset.stop(),
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          onHorizontalDragCancel: _settleBack,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _offset,
              child: widget.child,
              builder: (context, child) {
                final dx = _offset.value;
                final neighbour = dx < 0
                    ? widget.next
                    : dx > 0
                    ? widget.previous
                    : null;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // First, so it keeps its place in the Stack — and its
                    // loaded image — as the neighbour comes and goes.
                    _place(dx, child!),
                    if (neighbour != null)
                      _place(
                        dx < 0 ? dx + _width : dx - _width,
                        AppNetworkImage(
                          neighbour.imageUrl,
                          fit: BoxFit.contain,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Builds with [photo]'s proportions, width ÷ height: the ones saved with it
/// at upload until the picture has loaded, then the picture's own, which
/// also covers photos saved without them. Remembered per photo, so coming
/// back to one does not jump.
class _PhotoProportions extends StatefulWidget {
  final PhotoPost photo;
  final Widget Function(BuildContext context, double ratio) builder;

  const _PhotoProportions({required this.photo, required this.builder});

  @override
  State<_PhotoProportions> createState() => _PhotoProportionsState();
}

class _PhotoProportionsState extends State<_PhotoProportions> {
  static final _measured = <String, double>{};

  ImageStream? _stream;
  late final _listener = ImageStreamListener(_onImage, onError: (_, _) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(_PhotoProportions old) {
    super.didUpdateWidget(old);
    if (old.photo.imageUrl != widget.photo.imageUrl) _resolve();
  }

  void _resolve() {
    // The provider the large photo draws from, so measuring costs no second
    // download or decode.
    final stream = AppNetworkImage.provider(
      widget.photo.imageUrl,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  void _onImage(ImageInfo info, bool _) {
    final ratio = info.image.width / info.image.height;
    final url = widget.photo.imageUrl;
    if (!ratio.isFinite || ratio <= 0 || _measured[url] == ratio) return;
    _measured[url] = ratio;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saved = widget.photo.aspectRatio;
    final ratio =
        _measured[widget.photo.imageUrl] ??
        (saved.isFinite && saved > 0 ? saved : 1.0);
    return widget.builder(context, ratio);
  }
}
