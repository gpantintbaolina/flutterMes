class GmaoParameterType {
  final int id;
  final String name;
  final String description;

  GmaoParameterType({
    required this.id,
    required this.name,
    required this.description,
  });

  factory GmaoParameterType.fromJson(Map<String, dynamic> json) {
    return GmaoParameterType(
      id: json['id'],
      name: json['name'],
      description: json['description'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
