class CaeCompany {
  final int id;
  final String name;
  CaeCompany({
    required this.id,
    required this.name,
  });

  factory CaeCompany.fromJson(Map<String, dynamic> json) {
    return CaeCompany(id: json['id'], name: json['name']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
