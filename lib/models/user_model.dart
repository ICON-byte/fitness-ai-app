class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final int? age;
  final String? gender;
  final double? weightKg;
  final double? heightCm;
  final String? fitnessGoal;
  final String? activityLevel;
  final String? dietaryPreference;
  final bool profileComplete;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    this.age,
    this.gender,
    this.weightKg,
    this.heightCm,
    this.fitnessGoal,
    this.activityLevel,
    this.dietaryPreference,
    this.profileComplete = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'age': age,
      'gender': gender,
      'weightKg': weightKg,
      'heightCm': heightCm,
      'fitnessGoal': fitnessGoal,
      'activityLevel': activityLevel,
      'dietaryPreference': dietaryPreference,
      'profileComplete': profileComplete,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      fullName: map['fullName'] ?? '',
      email: map['email'] ?? '',
      age: map['age'],
      gender: map['gender'],
      weightKg: (map['weightKg'] is int)
          ? (map['weightKg'] as int).toDouble()
          : map['weightKg'],
      heightCm: (map['heightCm'] is int)
          ? (map['heightCm'] as int).toDouble()
          : map['heightCm'],
      fitnessGoal: map['fitnessGoal'],
      activityLevel: map['activityLevel'],
      dietaryPreference: map['dietaryPreference'],
      profileComplete: map['profileComplete'] ?? false,
    );
  }
}
