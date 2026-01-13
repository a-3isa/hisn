class SurahInfo {
  final int id;
  final String nameAr;
  final String nameEn;
  final int verseCount;
  final String type; // 'meccan' or 'medinan'
  final int startPage;

  const SurahInfo({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.verseCount,
    required this.type,
    required this.startPage,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'verseCount': verseCount,
      'type': type,
      'startPage': startPage,
    };
  }

  factory SurahInfo.fromMap(Map<String, dynamic> map) {
    return SurahInfo(
      id: map['id'] as int,
      nameAr: map['nameAr'] as String,
      nameEn: map['nameEn'] as String,
      verseCount: map['verseCount'] as int,
      type: map['type'] as String,
      startPage: map['startPage'] as int,
    );
  }
}
