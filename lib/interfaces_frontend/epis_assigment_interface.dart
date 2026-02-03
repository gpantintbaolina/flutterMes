class EpisAssigmentInterface {
  final int id;
  final String name;
  final bool sign;
  EpisAssigmentInterface(
      {required this.id, required this.name, required this.sign});

  factory EpisAssigmentInterface.fromJson(Map<String, dynamic> json) {
    return EpisAssigmentInterface(
        id: json['id'],
        name: json['episepis']['name_epis'],
        sign: json['sign'] == null ? false : true);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
