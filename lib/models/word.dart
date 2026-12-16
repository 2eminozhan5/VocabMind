class Word {
  final int id;

  String english;
  String turkish;
  String level;
  String type;
  String example;
  String exampleTranslation;

  bool isFavorite;

  int correctCount;
  int wrongCount;
  int streak;

  DateTime? nextReview;

  Word({
    required this.id,
    required this.english,
    required this.turkish,
    required this.level,
    required this.type,
    required this.example,
    required this.exampleTranslation,
    this.isFavorite = false,
    this.correctCount = 0,
    this.wrongCount = 0,
    this.streak = 0,
    this.nextReview,
  });

  // Toplam cevap sayısı
  int get totalAnswers {
    return correctCount + wrongCount;
  }

  // Başarı yüzdesi
  double get successRate {
    if (totalAnswers == 0) {
      return 0;
    }

    return (correctCount / totalAnswers) * 100;
  }

  // Öğrenme durumu
  String get learningStatus {
    if (totalAnswers == 0) {
      return 'Yeni';
    }

    if (streak >= 3) {
      return 'Öğrenildi';
    }

    return 'Öğreniliyor';
  }

  // Tekrar zamanı kontrolü
  bool get needsReview {
    if (nextReview == null) {
      return false;
    }

    return !nextReview!.isAfter(DateTime.now());
  }

  // Favorilere ekleme ve çıkarma
  void toggleFavorite() {
    isFavorite = !isFavorite;
  }

  // Doğru cevap işlemi
  void correctAnswer() {
    correctCount++;
    streak++;

    if (streak == 1) {
      nextReview = DateTime.now().add(
        const Duration(days: 1),
      );
    } else if (streak == 2) {
      nextReview = DateTime.now().add(
        const Duration(days: 3),
      );
    } else if (streak == 3) {
      nextReview = DateTime.now().add(
        const Duration(days: 7),
      );
    } else {
      nextReview = DateTime.now().add(
        const Duration(days: 15),
      );
    }
  }

  // Yanlış cevap işlemi
  void wrongAnswer() {
    wrongCount++;
    streak = 0;

    nextReview = DateTime.now().add(
      const Duration(minutes: 10),
    );
  }

  // Veritabanına aktarılacak bilgiler
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'english': english,
      'turkish': turkish,
      'level': level,
      'type': type,
      'example': example,
      'exampleTranslation': exampleTranslation,
      'isFavorite': isFavorite ? 1 : 0,
      'correctCount': correctCount,
      'wrongCount': wrongCount,
      'streak': streak,
      'nextReview': nextReview?.millisecondsSinceEpoch,
    };
  }

  // Veritabanından kelime oluşturma
  factory Word.fromMap(Map<String, dynamic> map) {
    return Word(
      id: map['id'],
      english: map['english'],
      turkish: map['turkish'],
      level: map['level'],
      type: map['type'],
      example: map['example'],
      exampleTranslation: map['exampleTranslation'],
      isFavorite: map['isFavorite'] == 1,
      correctCount: map['correctCount'] ?? 0,
      wrongCount: map['wrongCount'] ?? 0,
      streak: map['streak'] ?? 0,
      nextReview: map['nextReview'] != null
          ? DateTime.fromMillisecondsSinceEpoch(
              map['nextReview'],
            )
          : null,
    );
  }
}