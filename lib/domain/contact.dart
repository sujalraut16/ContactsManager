class Contact {
  Contact({
    required this.localId,
    this.remoteId,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    this.image,
    this.age,
    this.gender,
    this.address,
    this.city,
    this.state,
    this.country,
    this.company,
    this.syncStatus = 'synced',
    this.isDeleted = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  final String localId;
  final int? remoteId;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? image;
  final int? age;
  final String? gender;
  final String? address;
  final String? city;
  final String? state;
  final String? country;
  final String? company;
  final String syncStatus;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get fullName =>
      '$firstName ${lastName.trim()}'.trim().replaceAll(RegExp(r'\s+'), ' ');

  Contact copyWith({
    String? localId,
    int? remoteId,
    bool clearRemoteId = false,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? image,
    int? age,
    String? gender,
    String? address,
    String? city,
    String? state,
    String? country,
    String? company,
    String? syncStatus,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      Contact(
        localId: localId ?? this.localId,
        remoteId: clearRemoteId ? null : remoteId ?? this.remoteId,
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        image: image ?? this.image,
        age: age ?? this.age,
        gender: gender ?? this.gender,
        address: address ?? this.address,
        city: city ?? this.city,
        state: state ?? this.state,
        country: country ?? this.country,
        company: company ?? this.company,
        syncStatus: syncStatus ?? this.syncStatus,
        isDeleted: isDeleted ?? this.isDeleted,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toApiJson() => {
        if (remoteId != null) 'id': remoteId,
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'phone': phone,
        if (image != null) 'image': image,
        if (age != null) 'age': age,
        if (gender != null) 'gender': gender,
        'address': address,
        'city': city,
        'state': state,
        'country': country,
        'company': company,
      };

  factory Contact.fromApi(Map<String, dynamic> json) {
    final address = json['address'];
    final company = json['company'];
    return Contact(
      localId: 'remote_${json['id']}',
      remoteId: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? ''),
      firstName: json['firstName']?.toString() ?? '',
      lastName: json['lastName']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      image: json['image']?.toString(),
      age: json['age'] is int
          ? json['age'] as int
          : int.tryParse(json['age']?.toString() ?? ''),
      gender: json['gender']?.toString(),
      address: address is Map ? address['address']?.toString() : null,
      city: address is Map ? address['city']?.toString() : null,
      state: address is Map ? address['state']?.toString() : null,
      country: address is Map ? address['country']?.toString() : null,
      company: company is Map ? company['name']?.toString() : company?.toString(),
      syncStatus: 'synced',
    );
  }
}
