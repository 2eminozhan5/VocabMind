import '../models/word.dart';

// Günlük konuşma, iş, akademik. Genel gelişim defterdeki örneği kullanır.
const _examples = {
 'book': [
 ('I read a book before bed.', 'Yatmadan önce kitap okurum.'),
 ('The book is on my desk at work.', 'Kitap iş yerindeki masamda.'),
 ('We use this book in class.', 'Derste bu kitabı kullanıyoruz.')],
 'water': [
 ('Can I have some water?', 'Biraz su alabilir miyim?'),
 ('There is water in the meeting room.', 'Toplantı odasında su var.'),
 ('Plants need water to grow.', 'Bitkilerin büyümek için suya ihtiyacı var.')],
 'journey': [
 ('How was your journey home?', 'Eve yolculuğun nasıl geçti?'),
 ('The journey to the office takes an hour.', 'Ofise yolculuk bir saat sürüyor.'),
 ('We wrote about a long journey.', 'Uzun bir yolculuk hakkında yazdık.')],
 'ticket': [
 ('I bought a ticket for the train.', 'Tren için bilet aldım.'),
 ('Keep your ticket for the expense report.', 'Masraf raporu için biletini sakla.'),
 ('A student ticket costs less.', 'Öğrenci bileti daha ucuzdur.')],
 'prepare': [
 ('I prepare dinner at home.', 'Akşam yemeğini evde hazırlarım.'),
 ('I prepare a report for the meeting.', 'Toplantı için rapor hazırlarım.'),
 ('I prepare for my final exam.', 'Final sınavıma hazırlanırım.')],
 'achieve': [
 ('I want to achieve my fitness goals.', 'Spor hedeflerime ulaşmak istiyorum.'),
 ('We can achieve our sales target.', 'Satış hedefimize ulaşabiliriz.'),
 ('How can students achieve better results?', 'Öğrenciler nasıl daha iyi sonuçlar alabilir?')],
 'avoid': [
 ('I avoid busy streets at night.', 'Geceleri kalabalık sokaklardan kaçınırım.'),
 ('Check the order to avoid delays.', 'Gecikmeleri önlemek için siparişi kontrol et.'),
 ('Use your own words to avoid plagiarism.', 'İntihalden kaçınmak için kendi ifadelerini kullan.')],
 'evaluate': [
 ('We need to evaluate our options before we move.', 'Taşınmadan önce seçeneklerimizi değerlendirmeliyiz.'),
 ('We evaluate each proposal carefully.', 'Her teklifi dikkatle değerlendiririz.'),
 ('Students evaluate the evidence in the article.', 'Öğrenciler makaledeki kanıtları değerlendirir.')],
 'maintain': [
 ('I try to maintain a regular sleep schedule.', 'Düzenli bir uyku saatini korumaya çalışırım.'),
 ('We maintain close contact with our clients.', 'Müşterilerimizle yakın iletişimi sürdürürüz.'),
 ('We must maintain a constant temperature.', 'Sıcaklığı sabit tutmalıyız.')],
};
(String,String) contextExample(Word w,String purpose) {
 final i=['Günlük konuşma','İş hayatı','Akademik eğitim'].indexOf(purpose);
 final examples=_examples[w.english];
 if(i<0||examples==null||w.id>100)return (w.example,w.exampleTranslation);
 return examples[i];
}
