class GmaoMonitoreoSelectorOption {
  final int id;
  final String optionName;
  final int selectorId;
  final Map others;

  GmaoMonitoreoSelectorOption({
    required this.id,
    required this.selectorId,
    required this.others,
    required this.optionName,
  });

  factory GmaoMonitoreoSelectorOption.fromJson(Map<String, dynamic> json) {
    return GmaoMonitoreoSelectorOption(
      id: json['id'],
      selectorId: json['selector_id'],
      others: json,
      optionName: json['option_name'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
    };
  }
}
