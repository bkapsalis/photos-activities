import '../models/models.dart';

/// The label on the photo page: the place, its town, and the day the photo
/// was taken, so a visitor can tell the season. A part the photo lacks is
/// left out with its dot. With no date in the file, no date: the upload day
/// can be years and seasons later.
String photoLabel(PhotoPost photo) => [
  photo.location.name.trim(),
  photo.location.region?.trim() ?? '',
  if (photo.metadata.takenAt case final takenAt?) takenOnLabel(takenAt),
].where((part) => part.isNotEmpty).join(' · ');

/// "Sep 26, 2026", in the reader's time zone.
String takenOnLabel(DateTime date) {
  const months = 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec';
  final local = date.toLocal();
  final month = months.split(' ')[local.month - 1];
  return '$month ${local.day}, ${local.year}';
}
