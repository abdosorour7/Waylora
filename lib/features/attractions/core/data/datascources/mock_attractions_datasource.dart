import '../models/attraction_model.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';

class MockAttractionsDataSource {
  static const List<AttractionModel> cairoAttractions = [
    AttractionModel(
      id: 'egyptian_museum',
      name: 'The Egyptian Museum',
      category: 'Museums',
      subtitleCategory: 'Museums & History',
      description: "Home to the world's largest collection of Pharaonic antiquities, featuring royal mummies, gilded sarcophagi, and treasures from Tutankhamun's tomb.",
      address: 'Tahrir Square, Cairo, Egypt',
      imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/The_Egyptian_Museum.jpg?width=800',
      rating: 4.8,
      reviewCount: 2418,
      latitude: 30.0478,
      longitude: 31.2336,
      distanceMeters: 100,
      isOpenNow: true,
      isIndoor: true,
      isRecommended: true,
    ),
    AttractionModel(
      id: 'coptic_museum',
      name: 'The Coptic Museum',
      category: 'History',
      subtitleCategory: 'History & Museums',
      description: 'Houses the richest collection of Coptic Christian art and artifacts in the world inside historic Old Cairo.',
      address: 'Mar Girgis, Old Cairo, Egypt',
      imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Coptic_Museum_in_Cairo.jpg?width=800',
      rating: 4.7,
      reviewCount: 1320,
      latitude: 30.0061,
      longitude: 31.2302,
      distanceMeters: 4200,
      isOpenNow: true,
      isIndoor: true,
      isRecommended: true,
    ),
    AttractionModel(
      id: 'khan_el_khalili',
      name: 'Khan el-Khalili Bazaar',
      category: 'Food',
      subtitleCategory: 'Shopping & Food',
      description: 'Iconic 14th-century souk known for brass lanterns, spices, handmade crafts, and historic coffeehouses.',
      address: 'El-Gamaleya, Cairo, Egypt',
      imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Khan_el-Khalili_2019.jpg?width=800',
      rating: 4.6,
      reviewCount: 5190,
      latitude: 30.0477,
      longitude: 31.2623,
      distanceMeters: 1800,
      isOpenNow: true,
      isIndoor: false,
      isRecommended: true,
    ),
    AttractionModel(
      id: 'citadel_of_saladin',
      name: 'Citadel of Saladin',
      category: 'History',
      subtitleCategory: 'History',
      description: 'Medieval Islamic-era fortification overlooking Cairo, home to the majestic Mosque of Muhammad Ali.',
      address: 'Al Abageyah, El Khalifa, Cairo, Egypt',
      imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Flickr_-_HuTect_ShOts_-_Citadel_of_Salah_El.Din_and_Masjid_Muhammad_Ali_%D9%82%D9%84%D8%B9%D8%A9_%D8%B5%D9%84%D8%A7%D8%AD_%D8%A7%D9%84%D8%AF%D9%8A%D9%86_%D8%A7%D9%84%D8%A3%D9%8A%D9%88%D8%A8%D9%8A_%D9%88%D9%85%D8%B3%D8%AC%D8%AF_%D9%85%D8%AD%D9%85%D8%AF_%D8%B9%D9%84%D9%8A_-_Cairo_-_Egypt_-_17_04_2010_(4).jpg?width=800',
      rating: 4.8,
      reviewCount: 4120,
      latitude: 30.0299,
      longitude: 31.2611,
      distanceMeters: 2400,
      isOpenNow: true,
      isIndoor: false,
      isRecommended: false,
    ),
    AttractionModel(
      id: 'al_azhar_park',
      name: 'Al-Azhar Park',
      category: 'Nature',
      subtitleCategory: 'Nature',
      description: 'Lush 30-hectare hilltop park offering panoramic sunset views of Historic Cairo, shaded gardens, and lakeside dining.',
      address: 'Salah Salem St, Cairo, Egypt',
      imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Azhar_Park_Cairo_View.jpg?width=800',
      rating: 4.7,
      reviewCount: 3890,
      latitude: 30.0406,
      longitude: 31.2647,
      distanceMeters: 2600,
      isOpenNow: true,
      isIndoor: false,
      isRecommended: false,
    ),
    AttractionModel(
      id: 'giza_pyramids',
      name: 'Pyramids of Giza',
      category: 'History',
      subtitleCategory: 'History & Landmarks',
      description: 'The last remaining Wonder of the Ancient World, featuring the Great Pyramid of Khufu and the Great Sphinx.',
      address: 'Al Haram, Giza, Egypt',
      imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/All_Gizah_Pyramids.jpg?width=800',
      rating: 4.9,
      reviewCount: 15400,
      latitude: 29.9792,
      longitude: 31.1342,
      distanceMeters: 14500,
      isOpenNow: false,
      isIndoor: false,
      isRecommended: true,
    ),
  ];

  static const Map<String, String> _openingHoursById = {
    'egyptian_museum': 'Mo-Su 08:00-17:00',
    'coptic_museum': 'Mo-Su 09:00-16:00',
    'khan_el_khalili': 'Mo-Su 10:00-23:00',
    'citadel_of_saladin': 'Mo-Su 08:00-17:00',
    'al_azhar_park': 'Mo-Su 09:00-22:00',
    'giza_pyramids': 'Mo-Su 07:00-17:00',
  };

  Future<List<AttractionModel>> fetchAttractions() async {
    await Future.delayed(const Duration(milliseconds: 250));
    final now = DateTime.now();

    return cairoAttractions.map((place) {
      final rawHours = _openingHoursById[place.id];
      final parsed = OpeningHoursParser.tryParse(rawHours);
      if (parsed == null) return place;

      return place.copyWith(isOpenNow: parsed.isOpenAt(now));
    }).toList();
  }
}
