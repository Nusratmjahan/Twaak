enum JournalEntryType { daily, recommendation }

class JournalEntry {
  JournalEntry({
    required this.dateIso,
    required this.checked,
    List<String>? photos,
    this.title,
    this.type = JournalEntryType.daily,
    List<String>? productIds,
    this.recommendation,
  })  : photos = photos ?? [],
        productIds = productIds ?? [];

  final String dateIso; // yyyy-MM-dd
  final bool checked;
  final List<String> photos; // list of image URLs or data URLs
  final String? title; // e.g. 'Recommendation'
  final JournalEntryType type;
  final List<String>
      productIds; // suggested product ids for recommendation entries
  final Map<String, dynamic>? recommendation; // full SKin AI payload when saved
}
