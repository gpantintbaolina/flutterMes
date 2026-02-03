class CaeTypeCompany {
  final int id;
  final String name;
  CaeTypeCompany({
    required this.id,
    required this.name,
  });

  factory CaeTypeCompany.fromJson(Map<String, dynamic> json) {
    return CaeTypeCompany(id: json['id'], name: json['name']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
