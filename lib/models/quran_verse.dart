class QuranVerse {
  final int? id;
  final int surahNumber;
  final String surahName;
  final int ayaNumber;
  final String text;
  final int page;

  const QuranVerse({
    this.id,
    required this.surahNumber,
    required this.surahName,
    required this.ayaNumber,
    required this.text,
    required this.page,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'surahNumber': surahNumber,
      'surahName': surahName,
      'ayaNumber': ayaNumber,
      'text': text,
      'page': page,
    };
  }

  String toJson() => toMap().toString();

  factory QuranVerse.fromMap(Map<String, dynamic> map) {
    return QuranVerse(
      id: map['id'] as int?,
      surahNumber: map['surahNumber'] as int,
      surahName: map['surahName'] as String,
      ayaNumber: map['ayaNumber'] as int,
      text: map['text'] as String,
      page: map['page'] as int,
    );
  }
}
