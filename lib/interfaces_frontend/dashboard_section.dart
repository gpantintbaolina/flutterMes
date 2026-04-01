class DashboardSection {
  String name;
  List<String> moduleKeys;

  DashboardSection({required this.name, required this.moduleKeys});

  Map<String, dynamic> toJson() => {
        'name': name,
        'moduleKeys': moduleKeys,
      };

  factory DashboardSection.fromJson(Map<String, dynamic> json) {
    return DashboardSection(
      name: json['name'] as String,
      moduleKeys: List<String>.from(json['moduleKeys']),
    );
  }
}
