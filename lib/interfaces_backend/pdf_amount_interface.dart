abstract class PdfAmountRaw {
  late int amount;
  late String txt;
}

class PdfAmountInterface implements PdfAmountRaw {
  @override
  int amount;

  @override
  String txt;
  PdfAmountInterface({required this.amount, required this.txt});
}
