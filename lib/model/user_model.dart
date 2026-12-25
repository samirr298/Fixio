class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String phone;
  final String role;
  final String address;
  final bool? pushNotificationsEnabled;
  final bool? smsNotificationsEnabled;
  final String? preferredLanguage;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.role,
    this.address = '',
    this.pushNotificationsEnabled,
    this.smsNotificationsEnabled,
    this.preferredLanguage,
  });

  bool get isCustomer => role.trim().toLowerCase() == 'customer';

  bool get isTechnician => role.trim().toLowerCase() == 'technician';

  bool get hasSupportedRole => isCustomer || isTechnician;

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'phone': phone,
      'role': role,
    };
    if (address.trim().isNotEmpty) map['address'] = address.trim();
    if (pushNotificationsEnabled != null) {
      map['pushNotificationsEnabled'] = pushNotificationsEnabled;
    }
    if (smsNotificationsEnabled != null) {
      map['smsNotificationsEnabled'] = smsNotificationsEnabled;
    }
    if (preferredLanguage != null && preferredLanguage!.trim().isNotEmpty) {
      map['preferredLanguage'] = preferredLanguage!.trim();
    }
    return map;
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] is String ? map['uid'] as String : '',
      fullName: map['fullName'] is String ? map['fullName'] as String : '',
      email: map['email'] is String ? map['email'] as String : '',
      phone: map['phone'] is String ? map['phone'] as String : '',
      role: map['role'] is String ? map['role'] as String : '',
      address: map['address'] is String ? map['address'] as String : '',
      pushNotificationsEnabled: map['pushNotificationsEnabled'] is bool
          ? map['pushNotificationsEnabled'] as bool
          : null,
      smsNotificationsEnabled: map['smsNotificationsEnabled'] is bool
          ? map['smsNotificationsEnabled'] as bool
          : null,
      preferredLanguage: map['preferredLanguage'] is String
          ? map['preferredLanguage'] as String
          : null,
    );
  }

  UserModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? phone,
    String? role,
    String? address,
    bool? pushNotificationsEnabled,
    bool? smsNotificationsEnabled,
    String? preferredLanguage,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      address: address ?? this.address,
      pushNotificationsEnabled:
          pushNotificationsEnabled ?? this.pushNotificationsEnabled,
      smsNotificationsEnabled:
          smsNotificationsEnabled ?? this.smsNotificationsEnabled,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
    );
  }
}
