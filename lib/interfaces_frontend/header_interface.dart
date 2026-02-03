class HeaderInterface {
  final String keyFrontEnd;
  final String? keyBackEnd;
  final dynamic typeValue;

  HeaderInterface({
    required this.keyFrontEnd,
    this.keyBackEnd,
    this.typeValue,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HeaderInterface &&
          runtimeType == other.runtimeType &&
          keyFrontEnd == other.keyFrontEnd &&
          keyBackEnd == other.keyBackEnd;

  @override
  int get hashCode => keyFrontEnd.hashCode ^ keyBackEnd.hashCode;

  Map<String, dynamic> toJson() {
    return {
      'keyFrontEnd': keyFrontEnd,
      'keyBackEnd': keyBackEnd,
      'typeValue': typeValue,
    };
  }
}
