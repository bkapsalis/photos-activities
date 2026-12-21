import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../utils/ad_placement.dart';
import 'ad_slot.dart';

/// A staggered photo grid with a full-width ad after every [adInterval]
/// photos. With an interval of 0 it is one plain grid.
///
/// An ad across the whole width needs level ground, so with ads the grid is
/// really several, one under the other in a single scroll view.
class MasonryWithAds extends StatelessWidget {
  final ScrollController? controller;
  final ScrollPhysics physics;
  final int crossAxisCount;
  final double spacing;
  final EdgeInsets padding;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int adInterval;

  /// See [adChunks].
  final bool adAtEnd;

  /// Stands in for the real ad in tests.
  final WidgetBuilder? adBuilder;

  const MasonryWithAds({
    super.key,
    this.controller,
    required this.physics,
    required this.crossAxisCount,
    required this.spacing,
    required this.padding,
    required this.itemCount,
    required this.itemBuilder,
    required this.adInterval,
    this.adAtEnd = false,
    this.adBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final chunks = adChunks(itemCount, interval: adInterval, adAtEnd: adAtEnd);
    return CustomScrollView(
      controller: controller,
      physics: physics,
      slivers: chunks.any((c) => c.adAfter)
          ? _runsAndAds(context, chunks)
          : [
              SliverPadding(
                padding: padding,
                sliver: SliverMasonryGrid.count(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: spacing,
                  crossAxisSpacing: spacing,
                  childCount: itemCount,
                  itemBuilder: itemBuilder,
                ),
              ),
            ],
    );
  }

  List<Widget> _runsAndAds(BuildContext context, List<AdChunk> chunks) => [
    for (final (i, chunk) in chunks.indexed) ...[
      _LazySliver(
        key: ValueKey('photos $i'),
        photosBefore: chunk.start,
        photos: chunk.length,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            padding.left,
            i == 0 ? padding.top : 0,
            padding.right,
            chunk.adAfter ? 0 : padding.bottom,
          ),
          child: _PhotoRun(
            chunk: chunk,
            crossAxisCount: crossAxisCount,
            spacing: spacing,
            itemBuilder: itemBuilder,
          ),
        ),
      ),
      if (chunk.adAfter)
        _LazySliver(
          key: ValueKey('ad $i'),
          keepOnceBuilt: true,
          child: Padding(
            // Just the grid's own gap, which is all that shows if the ad
            // takes no room.
            padding: EdgeInsets.fromLTRB(
              padding.left,
              spacing,
              padding.right,
              i == chunks.length - 1 ? padding.bottom : 0,
            ),
            child: adBuilder?.call(context) ?? const AdSlot(),
          ),
        ),
    ],
  ];
}

/// The photos between two ads, staggered like the rest of the grid.
///
/// All of them are built together. SliverMasonryGrid builds them one by one,
/// but only works as the last thing in a scroll view: once scrolled past, it
/// throws the reader back towards the top (flutter_staggered_grid_view
/// 0.7.0; see masonry_with_ads_test.dart).
class _PhotoRun extends StatelessWidget {
  final AdChunk chunk;
  final int crossAxisCount;
  final double spacing;
  final IndexedWidgetBuilder itemBuilder;

  const _PhotoRun({
    required this.chunk,
    required this.crossAxisCount,
    required this.spacing,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => StaggeredGrid.count(
    crossAxisCount: crossAxisCount,
    mainAxisSpacing: spacing,
    crossAxisSpacing: spacing,
    children: [
      for (var i = 0; i < chunk.length; i++)
        StaggeredGridTile.fit(
          crossAxisCellCount: 1,
          child: RepaintBoundary(child: itemBuilder(context, chunk.start + i)),
        ),
    ],
  );
}

/// Builds [child] only while it is on the screen or close to it, and leaves a
/// gap of the same height otherwise.
///
/// A scroll view builds the start of everything in it, however far down.
/// Without this all the ads would load at once, unseen, and every photo would
/// stay in memory.
class _LazySliver extends StatefulWidget {
  final Widget child;

  /// For ads: scrolling away and back finds the same ad, not a new request.
  final bool keepOnceBuilt;

  /// How many photos [child] holds and how many are above it, to guess its
  /// height before it is first built, so the scroll bar is about right.
  final int photos;
  final int photosBefore;

  const _LazySliver({
    super.key,
    required this.child,
    this.keepOnceBuilt = false,
    this.photos = 0,
    this.photosBefore = 0,
  });

  @override
  State<_LazySliver> createState() => _LazySliverState();
}

class _LazySliverState extends State<_LazySliver> {
  bool _built = false;

  /// [_LazySliver.child]'s height when it was last built.
  double? _height;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        if (_built) {
          final self = context.findRenderObject() as RenderSliver?;
          _height = self?.geometry?.scrollExtent ?? _height;
        }
        // The area kept ready is the screen and a little either side. It
        // starts this far into the sliver, and this much of it is left once
        // everything above has had its share.
        final start = constraints.scrollOffset + constraints.cacheOrigin;
        final height = _height;
        final near =
            constraints.remainingCacheExtent > 0 &&
            (height == null || start < height);
        _built = near || (_built && widget.keepOnceBuilt);
        return SliverToBoxAdapter(
          child: _built
              ? widget.child
              : SizedBox(height: height ?? _guess(constraints)),
        );
      },
    );
  }

  double _guess(SliverConstraints constraints) => widget.photosBefore == 0
      ? 0
      : constraints.precedingScrollExtent / widget.photosBefore * widget.photos;
}
