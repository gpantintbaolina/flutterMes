import 'package:flutter/cupertino.dart';
import 'package:flutter_application_1/final/page_builder.dart';
import 'package:flutter_application_1/interfaces_frontend/gmao_monitoreo_interface.dart';
import 'package:flutter_application_1/pages/cae_access.dart';
import 'package:flutter_application_1/pages/cae_companies_documents.dart';
import 'package:flutter_application_1/pages/cae_companies_list.dart';
import 'package:flutter_application_1/pages/cae_worker_form.dart';
import 'package:flutter_application_1/pages/cae_workers_list.dart';
import 'package:flutter_application_1/pages/cae_workers_tc2.dart';
import 'package:flutter_application_1/pages/dashboard.dart';
import 'package:flutter_application_1/pages/epis_assigment_list.dart';
import 'package:flutter_application_1/pages/gmao_asset2_list_page.dart';
import 'package:flutter_application_1/pages/gmao_maintenance_order_form.dart';
import 'package:flutter_application_1/pages/gmao_maintenance_order_list.dart';
import 'package:flutter_application_1/pages/gmao_maintenance_order_form_create.dart';
import 'package:flutter_application_1/pages/gmao_monitoreo_show.dart';
import 'package:flutter_application_1/pages/gmao_operations_edit.dart';
import 'package:flutter_application_1/pages/gmao_operations_list.dart';
import 'package:flutter_application_1/pages/gmao_operations_list_request_replament.dart';
import 'package:flutter_application_1/pages/gmao_replament_for_operation_list.dart';
import 'package:flutter_application_1/pages/gmao_report_merma_list.dart';
import 'package:flutter_application_1/pages/gmao_request_admin_form.dart';
import 'package:flutter_application_1/pages/gmao_request_admin_list.dart';
import 'package:flutter_application_1/pages/gmao_request_crud.dart';
import 'package:flutter_application_1/pages/gmao_request_list.dart';
import 'package:flutter_application_1/pages/gmao_specials_orders_create.dart';
import 'package:flutter_application_1/pages/gmao_specials_orders_list.dart';
import 'package:flutter_application_1/pages/login_page.dart';
import 'package:flutter_application_1/pages/intro_app.dart';
import 'package:flutter_application_1/pages/sga_albaran_form.dart';
import 'package:flutter_application_1/pages/sga_albaran_list.dart';
import 'package:flutter_application_1/pages/sga_albaran_reception_list.dart';
import 'package:flutter_application_1/pages/sga_article_transfers_list.dart';
import 'package:flutter_application_1/pages/sga_cross_docking_all.dart';
import 'package:flutter_application_1/pages/sga_entry_out_list.dart';
import 'package:flutter_application_1/pages/sga_etiquet_list.dart';
import 'package:flutter_application_1/pages/sga_expedition_providers.dart';
import 'package:flutter_application_1/pages/sga_inventory_submit_result.dart';
import 'package:flutter_application_1/pages/sga_inventory_tasks.dart';
import 'package:flutter_application_1/pages/sga_inventory_work_order.dart';
import 'package:flutter_application_1/pages/sga_list_actives.dart';
import 'package:flutter_application_1/pages/sga_list_qr_report.dart';
import 'package:flutter_application_1/pages/sga_location_crossdoking_form.dart';
import 'package:flutter_application_1/pages/sga_location_list.dart';
import 'package:flutter_application_1/pages/sga_location_unified_form.dart';
import 'package:flutter_application_1/pages/sga_order_lipasam_sap.dart';
import 'package:flutter_application_1/pages/sga_order_preparation_form.dart';
import 'package:flutter_application_1/pages/sga_picking.dart';
import 'package:flutter_application_1/pages/sga_quarantine_searh.dart';
import 'package:flutter_application_1/pages/sga_reception_distribution_list.dart';
import 'package:flutter_application_1/pages/sga_reception_form.dart';
import 'package:flutter_application_1/pages/sga_reception_list.dart';
import 'package:flutter_application_1/pages/sga_stock_list.dart';
import 'package:flutter_application_1/pages/sga_transfer_article_qr.dart';
import 'package:flutter_application_1/pages/staff_training_approvals.dart';
import 'package:go_router/go_router.dart';

class RoutesV2 {
  dashboardPage({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            settings: const RouteSettings(name: '/dashboardPage'),
            builder: (context) => const DashboardPage()));
  }

  trainingApprovals({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const StaffTrainingApprovals()));
  }

  gmaoMonitoreoShow(
      {required BuildContext context,
      required Function handleSend,
      required int idOrder,
      required GmaoMonitoreoInterface gmaoMonitoreoInterface}) async {
    return await Navigator.push(
        context,
        CupertinoPageRoute(
            settings: const RouteSettings(name: '/GmaoMonitoreoShow'),
            builder: (context) => GmaoMonitoreoShow(
                  handleSend: handleSend,
                  idOrder: idOrder,
                  gmaoMonitoreoInterface: gmaoMonitoreoInterface,
                )));
  }

  // DashboardPage

  introApp({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            settings: const RouteSettings(name: '/introApp'),
            builder: (context) => const IntroApp()));
  }

  logIn({required BuildContext context}) async {
    await Navigator.push(
        context, CupertinoPageRoute(builder: (context) => const LoginPage()));
  }

  gmaoList({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            settings: const RouteSettings(name: '/gmaoPendingList'),
            builder: (context) => const GmaoOperationsPage()));
  }

  gmaoMaintenanceOrders({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const GmaoMaintenanceOrderList()));
  }

  gmaoMaintenanceOrdersForm(
      {required BuildContext context, required int id}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => GmaoMaintenanceOrderForm(
                  id: id,
                )));
  }

  gmaoMaintenanceOrdersFormCreate({required BuildContext context}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const GmaoMaintenanceOrderFormCreate()));
  }
  // GmaoMmaintenanceOrderFormCreate

  gmaoSpecialOperationCreate({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const GmaoSpecialsOrderCrudPage()));
  }

  caeWorkerList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const CaeWorkersList()));
  }

  gmaoReportMerma({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const GmaoReportMermaList()));
  }

  gmaoRequestsCrud(
      {required BuildContext context,
      required int idForm,
      required String statusText}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => GmaoRequestCrud(
                  formUpdate: idForm,
                  statusText: statusText,
                )));
  }
  // GmaoRequestList

  gmaoRequestList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const GmaoRequestList()));
  }

  sgaInventoryTasks({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaInventoryTasks()));
  }

  sgaInventoryWorkOrder(
      {required int taskId, required BuildContext context}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => SgaInventoryWorkOrder(taskId: taskId)));
  }

  sgaInventorySubmitResult(
      {required int taskId,
      required Map<String, dynamic> submitResponse,
      required BuildContext context}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => SgaInventorySubmitResult(
                taskId: taskId, submitResponse: submitResponse)));
  }

  gmaoRequestAdminList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const GmaoRequestAdminList()));
  }

  gmaoRequestAdminForm({
    required BuildContext context,
    required id,
    required status,
  }) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) =>
                GmaoRequestAdminForm(id: id, status: status)));
  }

  businessesList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const CaeCompaniesList()));
  }

  episAssignmentList({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const EpisAssigmentListPage()));
  }

  accessFind({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const CaeAccessPage()));
  }

// GmaoAsset2ListPage
  gmaoAsset2List({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const GmaoAsset2ListPage()));
  }

  gmaoViewTechnicalTimers(
      {required BuildContext context,
      required int id,
      List<String> enabledFields = const []}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => GmaoOperationsEditPage(
                  id: id,
                  enabledFields: enabledFields,
                )));
  }

  gmaoOperationListRequestReplamentPage(
      {required BuildContext context, required int id}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => GmaoOperationListRequestReplamentPage(
                  id: id,
                )));
  }

  gmaoRemplamentForOperationPage(
      {required BuildContext context,
      required int id,
      required int idOrder}) async {
    await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => GmaoRemplamentForOperationPage(
                  id: id,
                  idOrder: idOrder,
                )));
  }

  sgaReceptions(
      {required BuildContext context,
      int? idForm,
      bool justPrint = false}) async {
    return await Navigator.push(
        context, CupertinoPageRoute(builder: (context) => SgaReceptionForm()));
  }

  sgaExpeditionProviders(
      {required BuildContext context, int? idForm, bool goBack = false}) async {
    return await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => SgaExpeditionProviders()));
  }

  sgaReceptionsList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaReceptionList()));
  }

  sgaReceptionDistributionList({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const SgaReceptionDistributionList()));
  }

  sgaLocations({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaLocationList()));
  }

  sgaLocationsUnifiedForm({required BuildContext context}) async {
    return await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const SgaLocationUnifiedForm()));
  }

  sgaOrderLipasamSapRoute({required BuildContext context}) async {
    return await Navigator.push(
        context, CupertinoPageRoute(builder: (context) => SgaPedidosList()));
  }

  sgaOrderCreateLipasamSapRoute({required BuildContext context}) async {
    return await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => SgaOrderLipasamSap()));
  }

  sgaNfcExchangeActives({required BuildContext context}) async {
    return await Navigator.push(
        context, CupertinoPageRoute(builder: (context) => SgaListActives()));
  }

  sgaPicking({required BuildContext context}) async {
    return await Navigator.push(
        context, CupertinoPageRoute(builder: (context) => const SgaPicking()));
  }

  sgaQuarantineSearch({required BuildContext context}) async {
    return await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaQuarantineSearh()));
  }

  sgaOrderPreparationForm({
    required BuildContext context,
  }) async {
    return await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => SgaOrderPreparationForm()));
  }

  sgaLocationsCrossDockingForm({
    required BuildContext context,
    int? idForm,
  }) async {
    return await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => SgaLocationCrossDockingForm(
                  idForm: idForm,
                )));
  }

  sgaEtiquetList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaEtiquetList()));
  }

  sgaSendSeveralArticles({required BuildContext context}) async {
    return await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => SgaCrossDockingAll()));
  }

  sgaAlbaranesList({required BuildContext context}) {
    Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaAlbaranList()));
  }

  sgaAlbaranReceptionList({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const SgaAlbaranReceptionList()));
  }

  sgaAlbaranesForm(
      {required BuildContext context,
      int? idForm,
      Map<String, dynamic>? details = const {},
      required String idAlbaran,
      required List articles}) async {
    return await Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => SgaAlbaranForm(
                idAlbaran: idAlbaran,
                products: articles,
                idForm: idForm,
                details: details)));
  }

  sgaArticleTransfersList({required BuildContext context}) {
    Navigator.push(
        context,
        CupertinoPageRoute(
            builder: (context) => const SgaArticleTransfersList()));
  }

  sgaTransferArticleQr({required BuildContext context}) async {
    await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaTransferArticleQr()));
  }

  sgaEntryOut({required BuildContext context}) async {
    await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaEntryOutList()));
  }

  sgaStock({required BuildContext context}) async {
    await Navigator.push(context,
        CupertinoPageRoute(builder: (context) => const SgaStockList()));
  }
}

final router = GoRouter(
  observers: [],
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const IntroApp(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) =>
          pageBuilder(context, state, const LoginPage()),
    ),
    GoRoute(
        path: '/auth',
        redirect: (context, state) {
          return state.uri.path;
          // try {
          //   await validateUser(context, state);
          //   return null;
          // } catch (e) {
          //   return '/login';
          // }
        },
        routes: [
          GoRoute(
              path: 'dashboard',
              builder: (context, state) =>
                  pageBuilder(context, state, const DashboardPage())),
          GoRoute(
              path: 'module',
              redirect: (context, state) {
                return state.uri.path;
              },
              routes: [
                GoRoute(
                    path: 'gmao_assets2',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'list',
                        builder: (context, state) => pageBuilder(
                            context, state, const GmaoAsset2ListPage()),
                      ),
                    ]),
                GoRoute(
                    path: 'epis_assignment',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'list',
                        builder: (context, state) => pageBuilder(
                            context, state, const EpisAssigmentListPage()),
                      ),
                    ]),
                GoRoute(
                    path: 'workers',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'list',
                        builder: (context, state) =>
                            pageBuilder(context, state, const CaeWorkersList()),
                      ),
                      GoRoute(
                          path: ':id/update',
                          builder: (context, state) {
                            final int id =
                                int.parse(state.pathParameters['id'] ?? '0');
                            return pageBuilder(
                                context, state, CaeWorkerForm(id: id));
                          }),
                      GoRoute(
                        path: 'tc2',
                        builder: (context, state) =>
                            pageBuilder(context, state, const CaeWorkersTc2()),
                      ),
                    ]),
                GoRoute(
                    path: 'businesses',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'list',
                        builder: (context, state) => pageBuilder(
                            context, state, const CaeCompaniesList()),
                      ),
                      GoRoute(
                        path: 'list/:id/documents/:idType',
                        builder: (context, state) {
                          return pageBuilder(
                              context,
                              state,
                              CaeCompaniesDocumentsList(
                                  id: int.parse(
                                      state.pathParameters['id'] ?? '0'),
                                  idType: int.parse(
                                      state.pathParameters['idType'] ?? '0')));
                        },
                      ),
                    ]),
                GoRoute(
                    path: 'access',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'find',
                        builder: (context, state) =>
                            pageBuilder(context, state, const CaeAccessPage()),
                      ),
                    ]),
                GoRoute(
                    path: 'gmao_view_technical',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'list',
                        builder: (context, state) => pageBuilder(
                            context, state, const GmaoOperationsPage()),
                      ),
                      GoRoute(
                        path: 'edit/:id',
                        builder: (context, state) {
                          final int id =
                              int.parse(state.pathParameters['id'] ?? '0');
                          return pageBuilder(
                              context,
                              state,
                              GmaoOperationsEditPage(
                                id: id,
                              ));
                        },
                      ),
                      GoRoute(
                        path: 'list/replacements/:id/order/:idOrder',
                        builder: (context, state) => pageBuilder(
                            context,
                            state,
                            GmaoRemplamentForOperationPage(
                                id: int.parse(
                                    state.pathParameters['id'] ?? '0'),
                                idOrder: int.parse(
                                    state.pathParameters['idOrder'] ?? '0'))),
                      ),
                      GoRoute(
                        path: 'list/request/replacements/:id',
                        builder: (context, state) => pageBuilder(
                            context,
                            state,
                            GmaoOperationListRequestReplamentPage(
                                id: int.parse(
                                    state.pathParameters['id'] ?? '0'))),
                      ),
                    ]),
                GoRoute(
                    path: 'gmao_special_orders',
                    redirect: (context, state) {
                      return state.uri.path;
                    },
                    routes: [
                      GoRoute(
                        path: 'list',
                        builder: (context, state) => pageBuilder(
                            context, state, const GmaoSpecialOrdersPage()),
                      ),
                      GoRoute(
                        path: 'create',
                        builder: (context, state) => pageBuilder(
                            context, state, const GmaoSpecialsOrderCrudPage()),
                      ),
                    ]),
              ])
        ]),
  ],
);
