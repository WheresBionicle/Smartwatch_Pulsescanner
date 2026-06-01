class UserProfile {
  final String gender;
  final int age;
  final double heightCm;
  final double weightKg;
  final bool smokes;
  final bool alcohol;
  final bool lowActivity;

  const UserProfile({
    required this.gender,
    required this.age,
    required this.heightCm,
    required this.weightKg,
    required this.smokes,
    required this.alcohol,
    required this.lowActivity,
  });

  Map<String, dynamic> toJson() => {
    'gender': gender,
    'age': age,
    'heightCm': heightCm,
    'weightKg': weightKg,
    'badHabits': {
      'smokes': smokes,
      'alcohol': alcohol,
      'lowActivity': lowActivity,
    },
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final badHabits =
        (json['badHabits'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    return UserProfile(
      gender: (json['gender'] ?? 'Не указан') as String,
      age: (json['age'] ?? 0) as int,
      heightCm: (json['heightCm'] ?? 0).toDouble(),
      weightKg: (json['weightKg'] ?? 0).toDouble(),
      smokes: (badHabits['smokes'] ?? false) as bool,
      alcohol: (badHabits['alcohol'] ?? false) as bool,
      lowActivity: (badHabits['lowActivity'] ?? false) as bool,
    );
  }
}
