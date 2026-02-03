class OperatorInterface {
  final String key;
  final String keyWord;

  OperatorInterface({
    required this.key,
    required this.keyWord,
  });

  factory OperatorInterface.fromJson(Map<String, dynamic> json) {
    return OperatorInterface(
      key: json['key'],
      keyWord: json['keyWord'],
    );
  }

  Map<String, dynamic> toJson() {
    return {};
  }
}
