import '../data/mock_data.dart';
import '../models/models.dart';

/// Whether a search for [query], already trimmed and lower-cased, finds
/// [photo]: its place's name or region contains it.
bool matchesSearch(PhotoPost photo, String query) =>
    photo.location.name.toLowerCase().contains(query) ||
    (photo.location.region?.toLowerCase().contains(query) ?? false);

/// Somewhere a search finds photos: a category, and how many.
typedef SearchMatches = ({int categoryIndex, int count});

/// Where a search for [query] finds photos that the category
/// [categoryIndex] and location tab [location] being shown leave out, since
/// a search only looks inside those.
///
/// First the rest of that category, when a location tab hides some of its
/// matches, then each other category with any, in the order of
/// [categories]. Empty when there are none anywhere else.
List<SearchMatches> searchMatchesElsewhere(
  List<PhotoPost> photos, {
  required String query,
  required int categoryIndex,
  String? location,
}) {
  if (query.isEmpty) return const [];
  final counts = List.filled(categories.length, 0);
  for (final photo in photos) {
    if (!matchesSearch(photo, query)) continue;
    // Compared as streamPhotosByCategory compares them.
    final index = categories.indexWhere(
      (category) =>
          category.trim().toLowerCase() == photo.category.trim().toLowerCase(),
    );
    if (index < 0) continue;
    final shown =
        index == categoryIndex &&
        (location == null || photo.location.name.trim() == location);
    if (!shown) counts[index]++;
  }
  return [
    if (counts[categoryIndex] > 0)
      (categoryIndex: categoryIndex, count: counts[categoryIndex]),
    for (var i = 0; i < categories.length; i++)
      if (i != categoryIndex && counts[i] > 0)
        (categoryIndex: i, count: counts[i]),
  ];
}
