class GeneralDocInterface {
  final String name;
  final String url;
  GeneralDocInterface({required this.name, required this.url});

  factory GeneralDocInterface.fromJson(Map<String, dynamic> json) {
    return GeneralDocInterface(name: json['name'], url: json['doc']);
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
