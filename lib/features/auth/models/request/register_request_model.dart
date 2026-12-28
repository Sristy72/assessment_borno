class RegisterRequestModel {
  final String name;
  final String email;
  final String password;
  final String? deviceName;

  const RegisterRequestModel({
    required this.name,
    required this.email,
    required this.password,
    this.deviceName,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'password': password,
        if (deviceName != null && deviceName!.isNotEmpty)
          'deviceName': deviceName,
      };
}
