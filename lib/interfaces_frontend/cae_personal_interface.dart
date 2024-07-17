class CaeWorker {
  final int? id;
  final String name;
  final String dni;
  final String firstLastName;
  final String secondLastName;
  final String photo;
  CaeWorker({
    this.id,
    required this.photo,
    required this.name,
    required this.dni,
    required this.firstLastName,
    required this.secondLastName,
  });

  factory CaeWorker.fromJson(Map<String, dynamic> json) {
    return CaeWorker(
      id: json['id'],
      name: json['name'],
      dni: json['dni'],
      photo: json['photo'] ?? '',
      firstLastName: json['first_last_name'],
      secondLastName: json['second_last_name'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
