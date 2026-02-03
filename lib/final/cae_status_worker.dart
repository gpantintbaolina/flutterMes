import 'package:flutter_application_1/interfaces_frontend/cae_status_worker.dart';

final List<CaeStatusWorker> caeStatusWorkers = [
  // {"name": "Inactivo", "id": 0},
  {"name": "Activo", "id": 1},
  {"name": "Deshabilitado", "id": 0}
].map((e) => CaeStatusWorker.fromJson(e)).toList();
