abstract class UserRaw {
  late int id;
  late String token;
}

class UserProfile implements UserRaw {
  @override
  int id;

  @override
  String token;
  UserProfile({required this.id, required this.token});
}
