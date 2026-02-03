class CaeTypeDocument {
  final int id;
  final String description;
  CaeTypeDocument({
    required this.id,
    required this.description,
  });

  factory CaeTypeDocument.fromJson(Map<String, dynamic> json) {
    return CaeTypeDocument(id: json['id'], description: json['description']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
