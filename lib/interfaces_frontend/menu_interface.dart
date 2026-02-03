abstract class ModuleRaw {
  late String name;
  late String key;
}

class Module implements ModuleRaw {
  @override
  String name;
  @override
  String key;
  Module({required this.name, required this.key});
}
