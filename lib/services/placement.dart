class Placement {
  static const items = [
    ('My sister ___ in Ankara.', 'lives', 'live', 'living', 'to live',
      'Dil bilgisi', 'Boşluğa uygun seçeneği seç.'),
    ('“Where is the nearest bus stop?”', 'Just across the street.', 'Every ten minutes.', 'Two tickets, please.', 'At half past nine.',
      'Günlük diyalog', 'Soruyu en uygun şekilde yanıtla.'),
    ('Can I borrow your umbrella? I’ll bring it back tomorrow.', 'Ödünç almak', 'Satın almak', 'Ödünç vermek', 'Tamir etmek',
      'Kelime', 'Bu cümlede “borrow” ne anlama geliyor?'),
    ('The library usually closes at 6 pm. Today it closes two hours earlier. Leo gets there at 5 pm.',
      'It is already closed.', 'It closes in one hour.', 'It opens in two hours.', 'It closes at 7 pm.',
      'Okuduğunu anlama', 'What does Leo find when he arrives?'),
    ('I haven’t seen Mina ___ we left school.', 'since', 'for', 'during', 'until',
      'Dil bilgisi', 'Boşluğa uygun seçeneği seç.'),
    ('“I’m afraid I can’t meet on Friday. Could we move it to Monday?”',
      'Sure. Would ten on Monday work for you?', 'Great, see you on Friday as planned.', 'Yes, Friday was two days ago.', 'No, I haven’t moved house.',
      'Günlük diyalog', 'Tarih değişikliğini kabul eden cevabı seç.'),
    ('I was reluctant to speak at first, but my friends encouraged me.',
      'İsteksiz', 'Sabırsız', 'Hevesli', 'Kararlı',
      'Kelime', 'Bu cümlede “reluctant” ne anlama geliyor?'),
    ('A café stopped giving away paper cups and offered a discount to customers who brought their own. A month later, it was selling just as much coffee but ordering fewer cups.',
      'More customers brought their own cups.', 'Customers stopped buying coffee.', 'The café increased its orders for cups.', 'The café stopped offering discounts.',
      'Okuduğunu anlama', 'Which explanation best fits the change?'),
    ('If I had known the road was closed, I ___ a different route yesterday.',
      'would have taken', 'will take', 'would take', 'have taken',
      'Dil bilgisi', 'Geçmişte gerçekleşmemiş bir durumu anlatan seçeneği seç.'),
    ('A company tested a shorter working week. Volunteers reported less stress, but most had already supported the idea before the trial. The director asked for a second trial with a randomly selected group.',
      'The volunteers may not represent all employees.', 'The first trial showed that stress had increased.', 'The volunteers were chosen at random.', 'The director had already decided to cancel the project.',
      'Okuduğunu anlama', 'Why did the director most likely request another trial?'),
  ];
  static Map<String,(int,int)> results(List<String> answers) {
    final scores = <String,(int,int)>{};
    for (var i=0; i<items.length; i++) {
      final q=items[i];
      final old=scores[q.$6] ?? (0,0);
      final correct=i<answers.length && answers[i]==q.$2;
      scores[q.$6]=(old.$1+(correct?1:0),old.$2+1);
    }
    return scores;
  }
}
