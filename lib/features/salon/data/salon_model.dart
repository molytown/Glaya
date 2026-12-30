class Salon {
  final String id;
  final String name;
  final String? description;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final double? lat;
  final double? lng;
  final String? coverImageUrl;
  final String? phone;
  final String? email;
  final String? website;
  final Map<String, dynamic>? openingHours;
  final double rating;
  final int reviewCount;
  final int staffCount;
  final bool isActive;
  final SalonOwner? owner;
  final String? ownerName; // flat field on membership payloads
  final List<SalonStaff> staff;
  final List<SalonStaff> activeStaff;

  Salon({
    required this.id,
    required this.name,
    this.description,
    this.address,
    this.city,
    this.state,
    this.country,
    this.lat,
    this.lng,
    this.coverImageUrl,
    this.phone,
    this.email,
    this.website,
    this.openingHours,
    this.rating = 0,
    this.reviewCount = 0,
    this.staffCount = 0,
    this.isActive = true,
    this.owner,
    this.ownerName,
    this.staff = const [],
    this.activeStaff = const [],
  });

  factory Salon.fromJson(Map<String, dynamic> j) {
    double? num_(dynamic v) => v == null ? null : double.tryParse(v.toString());
    return Salon(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? 'Salon',
      description: j['description']?.toString(),
      address: j['address']?.toString(),
      city: j['city']?.toString(),
      state: j['state']?.toString(),
      country: j['country']?.toString(),
      lat: num_(j['lat']),
      lng: num_(j['lng']),
      coverImageUrl: j['coverImageUrl']?.toString(),
      phone: j['phone']?.toString(),
      email: j['email']?.toString(),
      website: j['website']?.toString(),
      openingHours: j['openingHours'] is Map
          ? Map<String, dynamic>.from(j['openingHours'])
          : null,
      rating: double.tryParse('${j['rating'] ?? 0}') ?? 0,
      reviewCount: int.tryParse('${j['reviewCount'] ?? 0}') ?? 0,
      staffCount: int.tryParse('${j['staffCount'] ?? 0}') ?? 0,
      isActive: j['isActive'] != false,
      owner: j['owner'] is Map ? SalonOwner.fromJson(j['owner']) : null,
      ownerName: j['ownerName']?.toString(),
      staff: (j['staff'] as List? ?? [])
          .whereType<Map>()
          .map((e) => SalonStaff.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      activeStaff: (j['activeStaff'] as List? ?? j['staff'] as List? ?? [])
          .whereType<Map>()
          .map((e) => SalonStaff.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  String get locationLabel =>
      [city, state, country].where((e) => e != null && e.isNotEmpty).join(', ');
}

class SalonOwner {
  final String professionalId;
  final String? name;
  final String? businessName;
  final String? photoUrl;

  SalonOwner({required this.professionalId, this.name, this.businessName, this.photoUrl});

  factory SalonOwner.fromJson(Map<String, dynamic> j) => SalonOwner(
        professionalId: j['professionalId']?.toString() ?? '',
        name: j['name']?.toString(),
        businessName: j['businessName']?.toString(),
        photoUrl: j['photoUrl']?.toString(),
      );
}

class SalonStaff {
  final String id; // professional id
  final String? name;
  final String? photoUrl;
  final String? bio;
  final String? categoryName;
  final String? businessName;
  final double? rating;
  final int reviews;
  final String? membership;
  final bool isOwner;

  SalonStaff({
    required this.id,
    this.name,
    this.photoUrl,
    this.bio,
    this.categoryName,
    this.businessName,
    this.rating,
    this.reviews = 0,
    this.membership,
    this.isOwner = false,
  });

  factory SalonStaff.fromJson(Map<String, dynamic> j) => SalonStaff(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString(),
        photoUrl: j['photoUrl']?.toString(),
        bio: j['bio']?.toString(),
        categoryName: j['category'] is Map ? j['category']['name']?.toString() : null,
        businessName: j['businessName']?.toString(),
        rating: j['rating'] == null ? null : double.tryParse('${j['rating']}'),
        reviews: int.tryParse('${j['reviews'] ?? 0}') ?? 0,
        membership: j['membership']?.toString(),
        isOwner: j['isOwner'] == true,
      );
}

class SalonService {
  final String id;
  final String professionalId;
  final SalonStaff? professional;
  final String name;
  final double price;
  final String? currency;
  final int durationMins;
  final String? locationType;
  final String? imageUrl;
  final String? categoryName;

  SalonService({
    required this.id,
    required this.professionalId,
    this.professional,
    required this.name,
    this.price = 0,
    this.currency,
    this.durationMins = 0,
    this.locationType,
    this.imageUrl,
    this.categoryName,
  });

  factory SalonService.fromJson(Map<String, dynamic> j) => SalonService(
        id: j['id']?.toString() ?? '',
        professionalId: j['professionalId']?.toString() ?? '',
        professional: j['professional'] is Map
            ? SalonStaff.fromJson(Map<String, dynamic>.from(j['professional']))
            : null,
        name: j['name']?.toString() ?? 'Service',
        price: double.tryParse('${j['price'] ?? 0}') ?? 0,
        currency: j['currency']?.toString(),
        durationMins: int.tryParse('${j['durationMins'] ?? 0}') ?? 0,
        locationType: j['locationType']?.toString(),
        imageUrl: j['imageUrl']?.toString(),
        categoryName: j['category'] is Map ? j['category']['name']?.toString() : null,
      );
}

class SalonStats {
  final int totalBookings;
  final int completedBookings;
  final int upcomingBookings;
  final int cancelledBookings;
  final double revenue;
  final int staffCount;
  final int pendingInvites;

  SalonStats({
    this.totalBookings = 0,
    this.completedBookings = 0,
    this.upcomingBookings = 0,
    this.cancelledBookings = 0,
    this.revenue = 0,
    this.staffCount = 0,
    this.pendingInvites = 0,
  });

  factory SalonStats.fromJson(Map<String, dynamic> j) => SalonStats(
        totalBookings: int.tryParse('${j['totalBookings'] ?? 0}') ?? 0,
        completedBookings: int.tryParse('${j['completedBookings'] ?? 0}') ?? 0,
        upcomingBookings: int.tryParse('${j['upcomingBookings'] ?? 0}') ?? 0,
        cancelledBookings: int.tryParse('${j['cancelledBookings'] ?? 0}') ?? 0,
        revenue: double.tryParse('${j['revenue'] ?? 0}') ?? 0,
        staffCount: int.tryParse('${j['staffCount'] ?? 0}') ?? 0,
        pendingInvites: int.tryParse('${j['pendingInvites'] ?? 0}') ?? 0,
      );
}

class SalonMembership {
  final String? professionalId;
  final String? salonId;
  final String? membership; // 'invited' | 'active'
  final Salon? salon;

  SalonMembership({this.professionalId, this.salonId, this.membership, this.salon});

  factory SalonMembership.fromJson(Map<String, dynamic> j) => SalonMembership(
        professionalId: j['professionalId']?.toString(),
        salonId: j['salonId']?.toString(),
        membership: j['membership']?.toString(),
        salon: j['salon'] is Map ? Salon.fromJson(Map<String, dynamic>.from(j['salon'])) : null,
      );
}
