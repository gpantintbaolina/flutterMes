// final List<String> modulesActives = [
//   "gmao_view_technical",
//   'gmao_special_orders'
// ];

import 'package:flutter/material.dart';
import 'package:flutter_application_1/config/routes.dart';

ab() {}
// Modulos desarrollados con su enlace por defecto
final Map<String, Function(BuildContext context)> modulesActives = {
  // STAFF
  // 'training_approvals': (BuildContext context) {
  //   RoutesV2().trainingApprovals(context: context);
  // },
  // GMAO
  'gmao_maintenance_orders': (BuildContext context) {
    RoutesV2().gmaoMaintenanceOrders(context: context);
  },
  'gmao_view_technical': (BuildContext context) {
    RoutesV2().gmaoList(context: context);
  },
  'gmao_special_orders': (BuildContext context) {
    RoutesV2().gmaoSpecialOperationCreate(context: context);
  },
  'gmao_report_merma': (BuildContext context) {
    RoutesV2().gmaoReportMerma(context: context);
  },
  'gmao_requests': (BuildContext context) {
    RoutesV2().gmaoRequestList(context: context);
  },
  'gmao_requests_admin': (BuildContext context) {
    RoutesV2().gmaoRequestAdminList(context: context);
  },
  // CAE
  // 'workers': (BuildContext context) {
  //   RoutesV2().caeWorkerList(context: context);
  // },
  // 'businesses': (BuildContext context) {
  //   RoutesV2().businessesList(context: context);
  // },
  'access': (BuildContext context) {
    RoutesV2().accessFind(context: context);
  },
  // EPIS
  'epis_assignment': (BuildContext context) {
    RoutesV2().episAssignmentList(context: context);
  },
  // Solicitud de EPIs (misma key que la web: config/modules.js → epis_request)
  'epis_request': (BuildContext context) {
    RoutesV2().episRequestList(context: context);
  },
  // Aprobación de solicitudes (web: personal/episRequestApproval)
  'epis_request_approval': (BuildContext context) {
    RoutesV2().episRequestApproval(context: context);
  },
  // Solicitud grupal (web: personal/episgrouprequest)
  'epis_group_request': (BuildContext context) {
    RoutesV2().episGroupRequestList(context: context);
  },
  // ASSETS2
  'gmao_assets2': (BuildContext context) {
    RoutesV2().gmaoAsset2List(context: context);
  },
  // SGA
  'sgav2_locations': (BuildContext context) {
    // Ubicaciones
    RoutesV2().sgaLocationsUnifiedForm(context: context);
  },
  // 'sgav2_etiquet': (BuildContext context) {
  //   RoutesV2().sgaEtiquetList(context: context);
  // },
  'sgav2_receptions': (BuildContext context) {
    // Recepciones
    RoutesV2().sgaReceptionDistributionList(context: context);
  },
  'sgav2_albaran_receptions': (BuildContext context) {
    // Recepciones de Albarán (consulta/seguimiento)
    RoutesV2().sgaAlbaranReceptionList(context: context);
  },
  'sgav2_delivery_notes': (BuildContext context) {
    RoutesV2().sgaAlbaranesList(context: context);
  },
  'sgav2_article_transfers': (BuildContext context) {
    // Transferencias de artículos
    RoutesV2().sgaArticleTransfersList(context: context);
  },
  'sgav2_orders_lipasam': (BuildContext context) {
    // Pedidos de Lipasam
    RoutesV2().sgaOrderCreateLipasamSapRoute(context: context);
  },
  'sgav2_picking_lipasam': (BuildContext context) {
    // Picking de Lipasam
    RoutesV2().sgaPicking(context: context);
  },
  // // Articulos a validar guardado
  // 'sgav2_incidents': (BuildContext context) {
  //   RoutesV2().sgaOrderLipasamSapRoute(context: context);
  // },
  // 'sgav2_shipments': (BuildContext context) {
  //   RoutesV2().sgaExpeditionProviders(context: context);
  // },
  'sga_nfc_exchange_actives': (BuildContext context) {
    RoutesV2().sgaNfcExchangeActives(context: context);
  },
  'warehouse_stocks': (BuildContext context) {
    // Stocks Actual
    RoutesV2().sgaStock(context: context);
  },
  'sga_entry_out_articles': (BuildContext context) {
    // Entrada/Salida de artículos
    RoutesV2().sgaEntryOut(context: context);
  },
  // Planificacion de inventario
  'sgav2_inventory_tasks_app': (BuildContext context) {
    RoutesV2().sgaInventoryTasks(context: context);
  },
};
// "gmao_assets2"
