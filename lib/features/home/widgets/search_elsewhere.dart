import 'package:flutter/material.dart';

import '../../../core/data/mock_data.dart';
import '../../../core/models/models.dart';
import '../../../core/services/firestore_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/photo_search.dart';
import '../../../core/widgets/live_data.dart';

/// Under "No photos match", a button to each place the search does find
/// photos: the rest of the category, and the other categories.
///
/// A search only looks inside the category and location tab being shown,
/// so on its own "No photos match" said a place that is in the app, under
/// another category, was not there at all.
class SearchElsewhere extends StatelessWidget {
  /// The search, trimmed and lower-cased.
  final String query;
  final int categoryIndex;

  /// The location tab being shown; null for "All".
  final String? location;
  final ValueChanged<int> onCategoryChanged;

  /// Back to the category's "All" tab, for matches in its other locations.
  final VoidCallback onAllLocations;

  /// Every photo. Firestore's unless a test supplies its own.
  final Stream<List<PhotoPost>> Function()? photos;

  const SearchElsewhere({
    super.key,
    required this.query,
    required this.categoryIndex,
    required this.location,
    required this.onCategoryChanged,
    required this.onAllLocations,
    this.photos,
  });

  @override
  Widget build(BuildContext context) {
    // The same query the feed already listens to, so this is answered from
    // what the app has loaded: no further Firestore reads.
    return LiveData<List<PhotoPost>>(
      stream: photos ?? FirestoreService().streamAllPhotos,
      errorMessage: 'Photos could not be loaded.',
      // Only a pointer, so nothing while it loads or if it cannot.
      loading: const SizedBox.shrink(),
      errorBuilder: (_, _) => const SizedBox.shrink(),
      builder: (context, all) {
        final elsewhere = searchMatchesElsewhere(
          all,
          query: query,
          categoryIndex: categoryIndex,
          location: location,
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final match in elsewhere)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton.icon(
                  onPressed: match.categoryIndex == categoryIndex
                      ? onAllLocations
                      : () => onCategoryChanged(match.categoryIndex),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(_label(match), textAlign: TextAlign.center),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String _label(SearchMatches match) {
    final photos = match.count == 1 ? '1 photo' : '${match.count} photos';
    final category = categories[match.categoryIndex];
    return match.categoryIndex == categoryIndex
        ? 'Show $photos in all of $category'
        : 'Show $photos in $category';
  }
}
