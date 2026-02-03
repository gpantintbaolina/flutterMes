import 'package:flutter/material.dart';

class TenantClientProvider extends ChangeNotifier {
  String currentTenantClient = '';
  Map<String, Map<String, List<String>>> blackListeComponents = {
    'europastrytenerife': {
      'gmao_operations_list': [
        'tab_list',
        'btn_fin_de_jornada',
      ],
      'gmao_operations_edit': [
        'btn_request_recambios',
        'btn_list_recambios',
        'btn_tasks',
        'btn_no_work_by_recambios',
        'checklist_de_calidad',
        'btn_fin_de_jornada',
      ],
    },
  };
  updateTenantClient(String tenantClient) {
    currentTenantClient = tenantClient;
    notifyListeners();
  }

  bool hasToHideComponent(String componentKey, String subKey) {
    if (blackListeComponents.containsKey(currentTenantClient)) {
      if (blackListeComponents[currentTenantClient]!
          .containsKey(componentKey)) {
        if (blackListeComponents[currentTenantClient]![componentKey]!
            .contains(subKey)) {
          return true;
        }
      }
    }
    return false;
  }

  void removeOve() {
    notifyListeners();
  }
}
