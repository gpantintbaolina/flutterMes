class CaeStatusWorker {
  final int id;
  final String name;
  CaeStatusWorker({
    required this.id,
    required this.name,
  });

  factory CaeStatusWorker.fromJson(Map<String, dynamic> json) {
    return CaeStatusWorker(id: json['id'], name: json['name']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
