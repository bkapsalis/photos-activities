/// A run of photos: [length] of them from [start], and whether an ad follows.
typedef AdChunk = ({int start, int length, bool adAfter});

/// Splits [count] photos into runs of [interval] with an ad between runs.
///
/// An ad only ever sits between two runs, so a list of [interval] or fewer
/// photos has none, and none ends the list. With [adAtEnd], a last run that
/// is full gets one too: an ad after every [interval] photos, wherever the
/// list stops.
///
/// An [interval] below 1 means no ads: one run with everything in it.
List<AdChunk> adChunks(
  int count, {
  required int interval,
  bool adAtEnd = false,
}) {
  if (count <= 0) return const [];
  if (interval < 1) return [(start: 0, length: count, adAfter: false)];
  return [
    for (var start = 0; start < count; start += interval)
      (
        start: start,
        length: count - start < interval ? count - start : interval,
        adAfter:
            start + interval < count || (adAtEnd && start + interval == count),
      ),
  ];
}
