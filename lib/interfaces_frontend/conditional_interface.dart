class ConditionalInterface {
  final String key;
  final String keyWord;

  ConditionalInterface({
    required this.key,
    required this.keyWord,
  });

  factory ConditionalInterface.fromJson(Map<String, dynamic> json) {
    return ConditionalInterface(
      key: json['key'],
      keyWord: json['keyWord'],
    );
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
