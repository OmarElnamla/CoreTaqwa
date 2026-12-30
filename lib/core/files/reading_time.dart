/// About how many minutes a book takes, as its creator thinks: from the fast to
/// the slow readers.
typedef ReadingTime = ({int from, int to});

/// Null when the creator said nothing, as for books from before FR-73.
ReadingTime? readingTimeFrom(Map<String, dynamic> row) =>
    switch ((row['read_minutes_from'], row['read_minutes_to'])) {
      (final int from, final int to) => (from: from, to: to),
      _ => null,
    };
