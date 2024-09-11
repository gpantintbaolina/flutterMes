class CaeDocumentCompanyInterface {
  final int? id;
  final String description;
  final String code;
  int active;
  CaeDocumentCompanyInterface({
    this.id,
    required this.active,
    required this.description,
    required this.code,
  });

  factory CaeDocumentCompanyInterface.fromJson(Map<String, dynamic> json) {
    print('aaactive ${json['active']}');
    return CaeDocumentCompanyInterface(
      id: json['id'],
      description: json['description'],
      code: json['code'],
      active: json['active'],
    );
  }

  Map<String, dynamic> toJson() {
    return {};
  }

  updateActive({required int actv}) {
    active = actv;
  }
}
