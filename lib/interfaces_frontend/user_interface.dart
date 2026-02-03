abstract class UserRaw {
  late int id;
  late String username;
  late String email;
  late List permissions;
  late List groups;
}

class UserProfile implements UserRaw {
  @override
  int id;
  @override
  String username;
  @override
  String email;
  @override
  List permissions;
  @override
  List groups;

  @override
  UserProfile(
      {required this.username,
      required this.id,
      required this.email,
      required this.permissions,
      required this.groups});
}
