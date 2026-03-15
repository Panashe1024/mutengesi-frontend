class User {
  final int id;
  final String email;
  final String? emailVerifiedAt;

  User({required this.id, required this.email, this.emailVerifiedAt});

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'],
      email: json['email'],
      emailVerifiedAt: json['email_verified_at'],
    );
  }
}