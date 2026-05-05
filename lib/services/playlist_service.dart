import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';

class PlaylistService {
  // Surah names in order (1-114)
  static const List<String> _surahNames = [
    'Al-Fatihah',
    'Al-Baqarah',
    'Ali Imran',
    'An-Nisa',
    'Al-Maidah',
    'Al-Anam',
    'Al-Araf',
    'Al-Anfal',
    'At-Tawbah',
    'Yunus',
    'Hud',
    'Yusuf',
    'Ar-Rad',
    'Ibrahim',
    'Al-Hijr',
    'An-Nahl',
    'Al-Isra',
    'Al-Kahf',
    'Maryam',
    'Ta-Ha',
    'Al-Anbiya',
    'Al-Hajj',
    'Al-Muminun',
    'An-Nur',
    'Al-Furqan',
    'Ash-Shuara',
    'An-Naml',
    'Al-Qasas',
    'Al-Ankabut',
    'Ar-Rum',
    'Luqman',
    'As-Sajdah',
    'Al-Ahzab',
    'Saba',
    'Fatir',
    'Ya-Sin',
    'As-Saffat',
    'Sad',
    'Az-Zumar',
    'Ghafir',
    'Fussilat',
    'Ash-Shura',
    'Az-Zukhruf',
    'Ad-Dukhan',
    'Al-Jathiyah',
    'Al-Ahqaf',
    'Muhammad',
    'Al-Fath',
    'Al-Hujurat',
    'Qaf',
    'Adh-Dhariyat',
    'At-Tur',
    'An-Najm',
    'Al-Qamar',
    'Ar-Rahman',
    'Al-Waqiah',
    'Al-Hadid',
    'Al-Mujadila',
    'Al-Hashr',
    'Al-Mumtahanah',
    'As-Saf',
    'Al-Jumuah',
    'Al-Munafiqun',
    'At-Taghabun',
    'At-Talaq',
    'At-Tahrim',
    'Al-Mulk',
    'Al-Qalam',
    'Al-Haqqah',
    'Al-Maarij',
    'Nuh',
    'Al-Jinn',
    'Al-Muzzammil',
    'Al-Muddaththir',
    'Al-Qiyamah',
    'Al-Insan',
    'Al-Mursalat',
    'An-Naba',
    'An-Naziat',
    'Abasa',
    'At-Takwir',
    'Al-Infitar',
    'Al-Mutaffifin',
    'Al-Inshiqaq',
    'Al-Buruj',
    'At-Tariq',
    'Al-Ala',
    'Al-Ghashiyah',
    'Al-Fajr',
    'Al-Balad',
    'Ash-Shams',
    'Al-Layl',
    'Ad-Duhaa',
    'Ash-Sharh',
    'At-Tin',
    'Al-Alaq',
    'Al-Qadr',
    'Al-Bayyinah',
    'Az-Zalzalah',
    'Al-Adiyat',
    'Al-Qariah',
    'At-Takathur',
    'Al-Asr',
    'Al-Humazah',
    'Al-Fil',
    'Quraysh',
    'Al-Maun',
    'Al-Kawthar',
    'Al-Kafirun',
    'An-Nasr',
    'Al-Masad',
    'Al-Ikhlas',
    'Al-Falaq',
    'An-Nas',
  ];

  Future<Map<String, List<Track>>> fetchPlaylist() async {
    // Fetch list of reciters from mp3quran API
    final response = await http
        .get(Uri.parse('https://www.mp3quran.net/api/v3/reciters?language=eng'))
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Failed to load reciters');
    }

    final Map<String, dynamic> json = jsonDecode(response.body);
    final List reciters = json['reciters'] ?? [];

    final Map<String, List<Track>> categories = {};

    // Take first 5 reciters to keep it manageable
    for (final reciter in reciters.take(5)) {
      final reciterName = reciter['name'] ?? 'Unknown';
      final moshaf = (reciter['moshaf'] as List?)?.first;
      if (moshaf == null) continue;

      final folderUrl = moshaf['server'] ?? '';
      if (folderUrl.isEmpty) continue;

      final List<Track> tracks = [];

      // Build track list for all 114 surahs
      for (int i = 1; i <= 114; i++) {
        final surahNum = i.toString().padLeft(3, '0');
        final audioUrl = '$folderUrl$surahNum.mp3';
        final surahName = i <= _surahNames.length
            ? _surahNames[i - 1]
            : 'Surah $i';

        tracks.add(
          Track(
            id: '${reciter['id']}_$i',
            title: '$surahName (Surah $i)',
            audioUrl: audioUrl,
            category: reciterName,
          ),
        );
      }

      categories[reciterName] = tracks;
    }

    return categories;
  }
}
