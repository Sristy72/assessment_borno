class LoginRequestModel {
  final String email;
  final String password;
  final String? deviceName;

  const LoginRequestModel({
    required this.email,
    required this.password,
    this.deviceName,
  });

  Map<String, dynamic> toJson() => {
        'email': email,
        'password': password,
        if (deviceName != null && deviceName!.isNotEmpty)
          'deviceName': deviceName,
      };
}
