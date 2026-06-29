import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'package:flutter_application_1/components/scaffold_getassets_component.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/services/httpClient.dart';

class CaeAccessPage extends StatefulWidget {
  const CaeAccessPage({super.key});

  @override
  State<CaeAccessPage> createState() => _CaeAccessPageState();
}

class _CaeAccessPageState extends State<CaeAccessPage> {
  List<Map<String, dynamic>> workplaces = [];
  int? selectedWorkplace;

  List<Map<String, dynamic>> businesses = [];
  int? selectedBusiness;

  List<Map<String, dynamic>> searchItems = [];
  Map<String, dynamic>? selectedSearchItem;
  String? selectedSearchValue;

  bool _itemsLoading = false;
  bool _validating = false;

  final PageController _pageController = PageController();
  int _currentPage = 0;

  Map<String, dynamic>? selectedData;
  bool? showBusinessCheck;
  List<Map<String, dynamic>> missingDocsBusiness = [];
  bool isIn = false;
  Map<String, dynamic> formRegister = {};

  final TextEditingController _entryTimeCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  final TextEditingController _departureDateCtrl = TextEditingController();
  final TextEditingController _departureTimeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final now = TimeOfDay.now();
    _entryTimeCtrl.text =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadWorkplaces();
      _loadBusinesses();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _entryTimeCtrl.dispose();
    _noteCtrl.dispose();
    _departureDateCtrl.dispose();
    _departureTimeCtrl.dispose();
    super.dispose();
  }

  void _goToPage1() {
    _pageController.animateToPage(1,
        duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
    setState(() => _currentPage = 1);
  }

  void _goToPage0() {
    setState(() {
      _currentPage = 0;
      selectedData = null;
      showBusinessCheck = null;
      missingDocsBusiness = [];
      isIn = false;
      formRegister = {};
    });
    _pageController.animateToPage(0,
        duration: const Duration(milliseconds: 350), curve: Curves.easeInOut);
  }

  Future<void> _loadWorkplaces() async {
    try {
      final res = await GetHttpClientCustom()
          .getDio(context: context, urlPath: 'api/v1/prl/cae/workplaces/list');
      final List data = res['data'] ?? res;
      if (mounted) {
        setState(() {
          workplaces = data
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    } on DioException catch (e) {
      if (mounted) snackBarFinalErrorFull(context: context, e: errorMessage(e));
    }
  }

  Future<void> _loadBusinesses() async {
    try {
      final res = await GetHttpClientCustom().getDio(
          context: context,
          urlPath: 'api/v1/prl/cae/business/list?mode=lightt&only_active=1');
      final List data = res['data'] ?? res;
      if (mounted) {
        setState(() {
          businesses = data
              .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    } on DioException catch (e) {
      if (mounted) snackBarFinalErrorFull(context: context, e: errorMessage(e));
    }
  }

  void _onWorkplaceChanged(int? id) {
    setState(() {
      selectedWorkplace = id;
      selectedBusiness = null;
      selectedSearchItem = null;
      selectedSearchValue = null;
      searchItems = [];
      selectedData = null;
      showBusinessCheck = null;
      missingDocsBusiness = [];
      isIn = false;
      formRegister = {};
    });
    _loadSearchItems(null);
  }

  Future<void> _loadSearchItems(int? businessId) async {
    if (selectedWorkplace == null) return;
    setState(() => _itemsLoading = true);
    try {
      final res = await GetHttpClientCustom().postUrl(
          context: context,
          urlPath: 'api/v1/prl/cae/access/list/?uid=access',
          jsonData: {
            'query': '',
            'prl_cae_business_id': businessId ?? '',
            'workplace_id': selectedWorkplace,
          });
      final raw = res['results'] ?? res;
      final List results =
          raw is List ? raw : (raw is Map ? (raw.values.toList()) : []);
      final items = results.map<Map<String, dynamic>>((item) {
        final m = Map<String, dynamic>.from(item as Map);
        if (m['type'] == 'worker') {
          m['showName'] =
              'Trabajador | ${m['business'] ?? ''} | ${m['dni'] ?? ''} | ${m['name'] ?? ''}';
        } else if (m['type'] == 'equipment') {
          final parts = <String>['Equipo/Vehículo'];
          if (m['business'] != null) parts.add(m['business'].toString());
          if (m['serial_number'] != null) {
            parts.add(m['serial_number'].toString());
          }
          if (m['description'] != null) parts.add(m['description'].toString());
          if (m['model'] != null) parts.add(m['model'].toString());
          if (m['brand'] != null) parts.add(m['brand'].toString());
          m['showName'] = parts.join(' | ');
        } else {
          m['showName'] = 'No encontrado';
        }
        return m;
      }).toList();
      if (mounted) {
        setState(() {
          searchItems = items;
          _itemsLoading = false;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _itemsLoading = false);
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    } catch (e) {
      if (mounted) setState(() => _itemsLoading = false);
    }
  }

  void _onBusinessChanged(int? id) {
    setState(() {
      selectedBusiness = id;
      selectedSearchItem = null;
      selectedSearchValue = null;
      selectedData = null;
      showBusinessCheck = null;
      missingDocsBusiness = [];
      isIn = false;
      formRegister = {};
    });
    _loadSearchItems(id);
  }

  void _onSearchItemSelected(String value) {
    final found = searchItems.firstWhere(
      (i) => i['showName'] == value,
      orElse: () => {},
    );
    setState(() {
      selectedSearchValue = value;
      selectedSearchItem = found.isNotEmpty ? found : null;
      selectedData = null;
      showBusinessCheck = null;
      missingDocsBusiness = [];
      isIn = false;
    });
  }

  bool _isSpecialAllow(Map<String, dynamic> data) {
    final info = data['info'] as Map<String, dynamic>?;
    if (info == null) return false;
    return (data['showAlert'] == 1 || data['showAlert'] == 0) &&
        info['special_permission'] == 1 &&
        info['special_permission_expired'] == false;
  }

  bool _validateTime(String time) {
    final regex = RegExp(r'^([01]?\d|2[0-3]):[0-5]\d$');
    return regex.hasMatch(time);
  }

  // Formatters compartidos para los campos de hora (formato militar HH:MM).
  static final List<TextInputFormatter> _timeFormatters = [
    _MilitaryTimeInputFormatter(),
  ];

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final parts = raw.split('-');
    if (parts.length != 3) return raw;
    return '${parts[2]}-${parts[1]}-${parts[0]}';
  }

  String _combineNames(dynamic arr) {
    if (arr == null) return '';
    if (arr is! List) return '';
    return arr.map((e) => e['name'] ?? '').join(', ');
  }

  Future<void> _validate() async {
    if (selectedSearchItem == null || selectedWorkplace == null) return;
    setState(() {
      _validating = true;
      selectedData = null;
      showBusinessCheck = null;
      missingDocsBusiness = [];
      isIn = false;
    });
    try {
      final id = selectedSearchItem!['id'];
      final type = selectedSearchItem!['type'];

      if (type == 'worker') {
        await _validateWorker(id);
      } else if (type == 'equipment') {
        await _validateEquipment(id);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          selectedData = null;
          _validating = false;
        });
        snackBarFinalErrorFull(context: context, e: e.toString());
      }
    }
  }

  Future<void> _validateWorker(dynamic id) async {
    // GET access/open?worker_id=X&workplace_id=Y
    // data: null → no entry open; data: {...} → already inside
    final checkRes = await GetHttpClientCustom().getDio(
      context: context,
      urlPath:
          'api/v1/prl/cae/access/open?worker_id=$id&workplace_id=$selectedWorkplace',
    );
    final checkData = checkRes['data'];
    if (checkData != null) {
      final entryRes = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/prl/cae/access/${checkData['id']}',
      );
      _buildFormRegisterWorker(
          Map<String, dynamic>.from(entryRes['data'] ?? checkData));
      if (mounted) {
        setState(() => _validating = false);
        _goToPage1();
      }
      return;
    }

    // POST workers/showAccess/{id}?uid=access  body: {}
    // Response: data = worker object with status, business, contracts embedded
    final workerRes = await GetHttpClientCustom().postUrl(
      context: context,
      urlPath: 'api/v1/prl/cae/workers/showAccess/$id?uid=access',
      jsonData: {},
    );
    final info = Map<String, dynamic>.from(workerRes['data'] as Map);
    final biz = info['business'] as Map?;
    final businessStatusBool =
        biz != null ? (biz['status'] == true || biz['status'] == 1) : true;

    List<Map<String, dynamic>> missingDocs = [];
    if (!businessStatusBool) {
      final missingRes = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/prl/cae/business/missingdocs/${info['prl_cae_business_id']}',
      );
      final missingList = missingRes['data'] ?? missingRes;
      if (missingList is List) {
        missingDocs = missingList
            .map<Map<String, dynamic>>(
                (e) => Map<String, dynamic>.from(e as Map))
            .where((d) => d['restriction'] == 1)
            .where((d) {
          final st = d['businessDocument']?['status'];
          if (st is Map) return st['id'] != 3 && st['id'] != 7;
          return true;
        }).toList();
      }
    }

    // GET workers/documents/{id}  → response: data.data (array)
    final docsRes = await GetHttpClientCustom().getDio(
      context: context,
      urlPath: 'api/v1/prl/cae/workers/documents/$id',
    );
    final docsRaw = docsRes['data'];
    final docsList = docsRaw is Map ? (docsRaw['data'] ?? []) : (docsRaw ?? []);
    final List<Map<String, dynamic>> filteredDocs = (docsList is List
            ? docsList
            : [])
        .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map))
        .where((d) => d['restriction'] == 1)
        .where((d) => d['workerDocument']?['status_id'] != 3)
        .toList();

    // GET contracts/worker/{id}/workplace/{workplaceId}  → response: data (array)
    final contractsRes = await GetHttpClientCustom().getDio(
      context: context,
      urlPath:
          'api/v1/prl/cae/contracts/worker/$id/workplace/$selectedWorkplace',
    );
    final contractsList = contractsRes['data'] ?? [];

    if (mounted) {
      setState(() {
        showBusinessCheck = businessStatusBool;
        missingDocsBusiness = missingDocs;
        selectedData = {
          'info': info,
          'showAlert': info['status'],
          'docs': {'data': filteredDocs},
          'contracts': contractsList is List ? contractsList : [],
          'img': info['worker_photo'] ?? info['photo'],
        };
        _validating = false;
      });
      _goToPage1();
    }
  }

  Future<void> _validateEquipment(dynamic id) async {
    // GET access/open?equipment_id=X&workplace_id=Y
    final checkRes = await GetHttpClientCustom().getDio(
      context: context,
      urlPath:
          'api/v1/prl/cae/access/open?equipment_id=$id&workplace_id=$selectedWorkplace',
    );
    final checkData = checkRes['data'];
    if (checkData != null) {
      final entryRes = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: 'api/v1/prl/cae/access/${checkData['id']}',
      );
      _buildFormRegisterEquipment(
          Map<String, dynamic>.from(entryRes['data'] ?? checkData));
      if (mounted) {
        setState(() => _validating = false);
        _goToPage1();
      }
      return;
    }

    final eqRes = await GetHttpClientCustom()
        .getDio(context: context, urlPath: 'api/v1/prl/cae/equipments/$id');
    final info = Map<String, dynamic>.from(eqRes['data'] ?? eqRes);
    final biz = info['business'] as Map?;
    final businessStatusBool =
        biz != null ? (biz['status'] == true || biz['status'] == 1) : true;

    List<Map<String, dynamic>> missingDocs = [];
    if (!businessStatusBool) {
      final missingRes = await GetHttpClientCustom().getDio(
        context: context,
        urlPath:
            'api/v1/prl/cae/businesses/documents/${info['prl_cae_business_id']}',
      );
      final missingList = missingRes['data'] ?? missingRes;
      if (missingList is List) {
        missingDocs = missingList
            .map<Map<String, dynamic>>(
                (e) => Map<String, dynamic>.from(e as Map))
            .where((d) => d['restriction'] == 1)
            .where((d) {
          final st = d['businessDocument']?['status'];
          if (st is Map) return st['id'] != 3 && st['id'] != 7;
          return true;
        }).toList();
      }
    }

    // GET equipment/documents/{id}
    final docsRes = await GetHttpClientCustom().getDio(
      context: context,
      urlPath: 'api/v1/prl/cae/equipments/documents/$id',
    );
    final docsRaw = docsRes['data'];
    final docsList =
        docsRaw is Map ? (docsRaw['data'] ?? docsRaw) : (docsRaw ?? []);
    final List<Map<String, dynamic>> filteredDocs = (docsList is List
            ? docsList
            : [])
        .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e as Map))
        .where((d) => d['restriction'] == 1)
        .where((d) {
      final st = d['equipmentDocument']?['status'];
      if (st is Map) return st['id'] != 3;
      return d['equipmentDocument']?['status_id'] != 3;
    }).toList();

    // GET contracts/equipment/{id}/workplace/{workplaceId}
    final contractsRes = await GetHttpClientCustom().getDio(
      context: context,
      urlPath:
          'api/v1/prl/cae/contracts/equipment/$id/workplace/$selectedWorkplace',
    );
    final contractsList = contractsRes['data'] ?? [];

    if (mounted) {
      setState(() {
        showBusinessCheck = businessStatusBool;
        missingDocsBusiness = missingDocs;
        selectedData = {
          'info': info,
          'showAlert': info['status'],
          'docs': filteredDocs,
          'contracts': contractsList is List ? contractsList : [],
          'img': info['photo'],
        };
        _validating = false;
      });
      _goToPage1();
    }
  }

  void _buildFormRegisterWorker(Map<String, dynamic> entryData) {
    final worker = entryData['worker'] as Map?;
    final biz = entryData['business'] as Map?;
    final wp = entryData['workplace'] as Map?;
    String entryDate = '', entryTime = '', departDate = '', departTime = '';
    final entry = entryData['entry']?.toString() ?? '';
    final depart = entryData['departure']?.toString() ?? '';
    if (entry.isNotEmpty) {
      final parts = entry.split(' ');
      entryDate = parts[0];
      entryTime = parts.length > 1 ? parts[1].substring(0, 5) : '';
    }
    if (depart.isNotEmpty) {
      final parts = depart.split(' ');
      departDate = parts[0];
      departTime = parts.length > 1 ? parts[1].substring(0, 5) : '';
    } else {
      departDate = DateTime.now().toIso8601String().substring(0, 10);
    }
    _departureDateCtrl.text = departDate;
    _departureTimeCtrl.text = departTime;
    setState(() {
      isIn = true;
      formRegister = {
        ...entryData,
        'name': worker?['name'] ?? 'N/A',
        'last_name': worker?['first_last_name'] ?? '',
        'description_equipment': 'N/A',
        'type_equipment': '',
        'business': biz?['name'] ?? '',
        'workplace': wp?['name'] ?? '',
        'entry_date': entryDate,
        'entry_time': entryTime,
        'departure_date': departDate,
        'departure_time': departTime,
      };
    });
  }

  void _buildFormRegisterEquipment(Map<String, dynamic> entryData) {
    final eq = entryData['equipment'] as Map?;
    final biz = entryData['business'] as Map?;
    final wp = entryData['workplace'] as Map?;
    String entryDate = '', entryTime = '', departDate = '', departTime = '';
    final entry = entryData['entry']?.toString() ?? '';
    final depart = entryData['departure']?.toString() ?? '';
    if (entry.isNotEmpty) {
      final parts = entry.split(' ');
      entryDate = parts[0];
      entryTime = parts.length > 1 ? parts[1].substring(0, 5) : '';
    }
    if (depart.isNotEmpty) {
      final parts = depart.split(' ');
      departDate = parts[0];
      departTime = parts.length > 1 ? parts[1].substring(0, 5) : '';
    } else {
      departDate = DateTime.now().toIso8601String().substring(0, 10);
    }
    _departureDateCtrl.text = departDate;
    _departureTimeCtrl.text = departTime;
    setState(() {
      isIn = true;
      formRegister = {
        ...entryData,
        'name': 'N/A',
        'last_name': '',
        'description_equipment': eq?['description_equipment'] ?? '',
        'type_equipment': eq?['type']?['description'] ?? '',
        'business': biz?['name'] ?? '',
        'workplace': wp?['name'] ?? '',
        'entry_date': entryDate,
        'entry_time': entryTime,
        'departure_date': departDate,
        'departure_time': departTime,
      };
    });
  }

  Future<void> _registerAccess() async {
    if (selectedSearchItem == null || selectedWorkplace == null) return;
    if (!_validateTime(_entryTimeCtrl.text)) {
      snackBarFinalErrorFull(
          context: context, e: 'Introduce la hora en formato 24h (HH:mm)');
      return;
    }
    setState(() => _validating = true);
    try {
      final date = DateTime.now().toIso8601String().substring(0, 10);
      final form = <String, dynamic>{
        'workplace_id': selectedWorkplace,
        'business_id': selectedBusiness,
        'time': '$date ${_entryTimeCtrl.text}:00',
        'note': _noteCtrl.text,
      };
      if (selectedSearchItem!['type'] == 'worker') {
        form['worker_id'] = selectedSearchItem!['id'];
      } else {
        form['equipment_id'] = selectedSearchItem!['id'];
      }
      await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/prl/cae/access/create',
          jsonData: FormData.fromMap(form));
      if (mounted) {
        snackBarFinalSucessFull(
            context: context, e: 'Acceso registrado exitosamente');
        setState(() {
          selectedSearchItem = null;
          selectedSearchValue = null;
          selectedData = null;
          _noteCtrl.clear();
          _validating = false;
        });
        // Volver a pag 0 para limpiar todo
        _goToPage0();
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _validating = false);
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  Future<void> _sendEditRegister() async {
    if (!_validateTime(_departureTimeCtrl.text)) {
      snackBarFinalErrorFull(
          context: context,
          e: 'Hora de salida no debe estar vacía y debe ser formato 24h');
      return;
    }
    if (_departureDateCtrl.text.isEmpty) {
      snackBarFinalErrorFull(
          context: context, e: 'Selecciona una fecha de salida');
      return;
    }
    setState(() => _validating = true);
    try {
      final id = formRegister['id'];
      final updatedForm = Map<String, dynamic>.from(formRegister);
      updatedForm['departure'] =
          '${_departureDateCtrl.text} ${_departureTimeCtrl.text}:00';
      updatedForm['_method'] = 'PUT';
      await GetHttpClientCustom().postDio(
          context: context,
          urlPath: 'api/v1/prl/cae/access/$id/times',
          jsonData: FormData.fromMap(updatedForm));
      if (mounted) {
        snackBarFinalSucessFull(context: context, e: 'Registro actualizado');
        setState(() {
          isIn = false;
          selectedSearchItem = null;
          selectedSearchValue = null;
          selectedData = null;
          formRegister = {};
          _validating = false;
        });
        // Volver a pag 0 para limpiar todo
        _goToPage0();
      }
    } on DioException catch (e) {
      if (mounted) {
        setState(() => _validating = false);
        snackBarFinalErrorFull(context: context, e: errorMessage(e));
      }
    }
  }

  // ──────────────────────────── UI ────────────────────────────

  Widget _buildPage0() {
    final primary = Theme.of(context).colorScheme.primary;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            margin: const EdgeInsets.only(bottom: 16, left: 8),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.security, color: primary, size: 20),
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Control de acceso',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: primary)),
                Text('Selecciona un lugar de trabajo y un elemento',
                    style:
                        TextStyle(fontSize: 11.5, color: Colors.grey.shade500)),
              ]),
            ]),
          ),
          const SizedBox(height: 20),
          SelectComponent(
            label: 'Lugar de trabajo',
            value: selectedWorkplace,
            items: workplaces
                .map((w) => DropdownMenuItem<int>(
                      value: w['id'] as int?,
                      child: Text(w['name']?.toString() ?? ''),
                    ))
                .toList(),
            onChanged:
                _validating ? null : (v) => _onWorkplaceChanged(v as int?),
          ),
          const SizedBox(height: 12),
          SelectComponent(
            label: 'Empresa',
            value: selectedBusiness,
            items: [
              ...businesses.map((b) => DropdownMenuItem<int>(
                    value: b['id'] as int?,
                    child: Text(b['name']?.toString() ?? ''),
                  )),
            ],
            onChanged:
                (_validating || _itemsLoading || selectedWorkplace == null)
                    ? null
                    : (v) => _onBusinessChanged(v as int?),
          ),
          const SizedBox(height: 12),
          if (_itemsLoading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
          ],
          _SearchSelectorField(
            label: 'Trabajador, vehículo o equipo',
            value: selectedSearchValue,
            items: searchItems,
            enabled: selectedWorkplace != null && !_itemsLoading,
            onSelected: _onSearchItemSelected,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: (selectedSearchItem == null || _validating)
                  ? null
                  : _validate,
              icon: _validating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.arrow_forward, size: 18),
              label: Text(_validating ? 'Validando...' : 'Validar'),
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (selectedSearchValue != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(children: [
                Icon(
                  selectedSearchItem?['type'] == 'worker'
                      ? Icons.person
                      : Icons.directions_car,
                  size: 14,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    selectedSearchValue!,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ]),
            ),
          _buildAccessResult(),
          _buildExitForm(),
        ],
      ),
    );
  }

  Widget _buildAccessResult() {
    final data = selectedData;
    if (data == null) return const SizedBox.shrink();

    final info = data['info'] as Map<String, dynamic>? ?? {};
    final showAlert = data['showAlert'];
    final isWorker = selectedSearchItem?['type'] == 'worker';
    final special = _isSpecialAllow(data);
    final primary = Theme.of(context).colorScheme.primary;

    if (showAlert != 0 && showAlert != 1) return const SizedBox.shrink();

    final allowed = showAlert == 1 || special;
    final Color statusColor = special
        ? Colors.orange.shade700
        : (showAlert == 1 ? Colors.green.shade700 : Colors.red.shade700);
    final Color statusBg = special
        ? Colors.orange.shade50
        : (showAlert == 1 ? Colors.green.shade50 : Colors.red.shade50);
    final Color statusBorder = special
        ? Colors.orange.shade200
        : (showAlert == 1 ? Colors.green.shade200 : Colors.red.shade200);
    final String statusLabel = special
        ? 'PERMISO ESPECIAL'
        : (showAlert == 1 ? 'ACCESO PERMITIDO' : 'ACCESO DENEGADO');
    final IconData statusIcon = special
        ? Icons.star_outline
        : (showAlert == 1 ? Icons.check_circle_outline : Icons.cancel_outlined);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        // Special permission banner
        if (special) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              border: Border.all(color: Colors.orange.shade300),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.star, size: 14, color: Colors.orange.shade700),
                  const SizedBox(width: 6),
                  Text('Permiso especial',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.orange.shade800)),
                ]),
                if ((info['permission_slip']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(info['permission_slip'].toString(),
                      style: TextStyle(
                          fontSize: 12, color: Colors.orange.shade700)),
                ],
                const SizedBox(height: 4),
                Text(
                  'Válido: ${_formatDate(info['special_permission_valid_from']?.toString())} → ${_formatDate(info['special_permission_valid_until']?.toString())}',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.orange.shade700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        // Main result card
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: statusBorder, width: 1.5),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                  color: statusColor.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status header strip
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(9)),
                ),
                child: Row(children: [
                  Icon(statusIcon, size: 20, color: statusColor),
                  const SizedBox(width: 8),
                  Text(statusLabel,
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                          letterSpacing: 0.3)),
                ]),
              ),
              // Body
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Foto del trabajador / equipo
                    _buildPhoto(isWorker),
                    // Info chips
                    if (isWorker)
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          if ((info['dni']?.toString() ?? '').isNotEmpty)
                            _CaeInfoChip(
                                label: 'DNI', value: info['dni'].toString()),
                          if ((info['name']?.toString() ?? '').isNotEmpty)
                            _CaeInfoChip(
                                label: 'Nombre',
                                value:
                                    '${info['name'] ?? ''} ${info['first_last_name'] ?? ''} ${info['second_last_name'] ?? ''}'
                                        .trim()),
                          if ((info['business'] as Map?)?['name'] != null)
                            _CaeInfoChip(
                                label: 'Empresa',
                                value: (info['business'] as Map)['name']
                                    .toString()),
                          if (_combineNames(info['workstations']).isNotEmpty)
                            _CaeInfoChip(
                                label: 'Puesto',
                                value: _combineNames(info['workstations'])),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          if ((info['description_equipment']?.toString() ?? '')
                              .isNotEmpty)
                            _CaeInfoChip(
                                label: 'Descripción',
                                value:
                                    info['description_equipment'].toString()),
                          if ((info['type'] as Map?)?['description'] != null)
                            _CaeInfoChip(
                                label: 'Tipo',
                                value: (info['type'] as Map)['description']
                                    .toString()),
                          if ((info['business'] as Map?)?['name'] != null)
                            _CaeInfoChip(
                                label: 'Empresa',
                                value: (info['business'] as Map)['name']
                                    .toString()),
                          if ((info['brand']?.toString() ?? '').isNotEmpty)
                            _CaeInfoChip(
                                label: 'Marca',
                                value: info['brand'].toString()),
                          if ((info['model']?.toString() ?? '').isNotEmpty)
                            _CaeInfoChip(
                                label: 'Modelo',
                                value: info['model'].toString()),
                          if ((info['serial_number']?.toString() ?? '')
                              .isNotEmpty)
                            _CaeInfoChip(
                                label: 'Nº serie',
                                value: info['serial_number'].toString()),
                        ],
                      ),
                    // Business access
                    if (showBusinessCheck != null) ...[
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      _buildBusinessAccessRow(),
                      if (missingDocsBusiness.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        ...missingDocsBusiness.map((d) => _CaeDocRow(
                            name: d['name']?.toString() ?? '', ok: false)),
                      ],
                    ],
                    _buildDocumentsList(data, isWorker),
                    _buildContractsList(data),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Entry form
        if (allowed) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: Colors.grey.shade200),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.login, size: 16, color: primary),
                  const SizedBox(width: 6),
                  Text('Registrar entrada',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: primary)),
                ]),
                const SizedBox(height: 12),
                TextFieldComponent(
                    label: 'Nota', controller: _noteCtrl, maxLines: 2),
                const SizedBox(height: 8),
                TextFieldComponent(
                  label: 'Hora',
                  controller: _entryTimeCtrl,
                  keyboardType: TextInputType.number,
                  formattings: _timeFormatters,
                  suffixIcon: const Icon(Icons.access_time),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _validating ? null : _registerAccess,
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Registrar acceso'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPhoto(bool isWorker) {
    final img = selectedData?['img'];
    if (img == null || img.toString().isEmpty) return const SizedBox.shrink();
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isWorker ? 50 : 10),
          child: Image.network(
            img,
            width: 96,
            height: 96,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return const SizedBox(
                width: 96,
                height: 96,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            },
            errorBuilder: (context, error, stack) => Container(
              width: 96,
              height: 96,
              color: Colors.grey.shade100,
              child: Icon(
                isWorker ? Icons.person : Icons.directions_car,
                size: 40,
                color: Colors.grey.shade400,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBusinessAccessRow() {
    if (showBusinessCheck == null) return const SizedBox.shrink();
    final info = (selectedData?['info'] as Map?) ?? {};
    final bizName = (info['business'] as Map?)?['name'] ?? '';
    final ok = showBusinessCheck!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: ok ? Colors.green.shade50 : Colors.red.shade50,
        border:
            Border.all(color: ok ? Colors.green.shade200 : Colors.red.shade200),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(children: [
        Icon(ok ? Icons.business : Icons.business_outlined,
            size: 15, color: ok ? Colors.green.shade700 : Colors.red.shade700),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '$bizName ${ok ? 'tiene acceso' : 'no tiene acceso'}',
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: ok ? Colors.green.shade800 : Colors.red.shade800),
          ),
        ),
      ]),
    );
  }

  Widget _buildDocumentsList(Map<String, dynamic> data, bool isWorker) {
    List docs;
    if (isWorker) {
      docs = (data['docs'] as Map?)?['data'] ?? [];
    } else {
      docs = data['docs'] is List ? data['docs'] : [];
    }
    if (docs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Text('Documentos pendientes',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600)),
        const SizedBox(height: 6),
        ...docs.map<Widget>((d) {
          int? statusId;
          if (isWorker) {
            statusId = d['workerDocument']?['status_id'] as int?;
          } else {
            final eqDoc = d['equipmentDocument'];
            if (eqDoc != null) {
              final st = eqDoc['status'];
              if (st != null) statusId = st['id'] as int?;
            }
          }
          return _CaeDocRow(
              name: d['name']?.toString() ?? '', ok: statusId == 3);
        }),
      ],
    );
  }

  Widget _buildContractsList(Map<String, dynamic> data) {
    final contracts = data['contracts'];
    if (contracts == null || contracts is! List || contracts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Text('Contratos',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600)),
        const SizedBox(height: 6),
        ...contracts.map<Widget>((c) {
          final expired = c['is_expired'] == true;
          return Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: expired ? Colors.red.shade50 : Colors.green.shade50,
              border: Border.all(
                  color: expired ? Colors.red.shade200 : Colors.green.shade200),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              Icon(expired ? Icons.cancel_outlined : Icons.check_circle_outline,
                  size: 15,
                  color: expired ? Colors.red.shade700 : Colors.green.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if ((c['code']?.toString() ?? '').isNotEmpty)
                      Text(c['code'].toString(),
                          style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade600,
                              letterSpacing: 0.5)),
                    if ((c['description']?.toString() ?? '').isNotEmpty)
                      Text(c['description'].toString(),
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: expired ? Colors.red.shade100 : Colors.green.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  expired ? 'Vencido' : 'Vigente',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: expired
                          ? Colors.red.shade700
                          : Colors.green.shade700),
                ),
              ),
            ]),
          );
        }),
      ],
    );
  }

  Widget _buildExitForm() {
    if (!isIn) return const SizedBox.shrink();
    final fr = formRegister;
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.05),
                  border: Border(
                      bottom:
                          BorderSide(color: primary.withValues(alpha: 0.15))),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(9)),
                ),
                child: Row(children: [
                  Icon(Icons.logout, size: 18, color: primary),
                  const SizedBox(width: 8),
                  Text('Registrar salida',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: primary)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Info chips
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        if (fr['name'] != 'N/A' &&
                            (fr['name']?.toString() ?? '').isNotEmpty)
                          _CaeInfoChip(
                              label: 'Nombre',
                              value: '${fr['name']} ${fr['last_name'] ?? ''}'
                                  .trim()),
                        if (fr['description_equipment'] != 'N/A' &&
                            (fr['description_equipment']?.toString() ?? '')
                                .isNotEmpty)
                          _CaeInfoChip(
                              label: 'Equipo',
                              value: fr['description_equipment'].toString()),
                        if ((fr['business']?.toString() ?? '').isNotEmpty)
                          _CaeInfoChip(
                              label: 'Empresa',
                              value: fr['business'].toString()),
                        if ((fr['workplace']?.toString() ?? '').isNotEmpty)
                          _CaeInfoChip(
                              label: 'Lugar',
                              value: fr['workplace'].toString()),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    // Entry datetime display
                    Row(children: [
                      Icon(Icons.login, size: 14, color: Colors.grey.shade500),
                      const SizedBox(width: 6),
                      Text('Entrada: ',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                              fontWeight: FontWeight.w500)),
                      Text(
                          '${fr['entry_date'] ?? ''} ${fr['entry_time'] ?? ''}'
                              .trim(),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                    ]),
                    const SizedBox(height: 12),
                    TextFieldComponent(
                      label: 'Fecha de salida',
                      controller: _departureDateCtrl,
                      readOnly: true,
                      suffixIcon: const Icon(Icons.calendar_today),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          _departureDateCtrl.text =
                              picked.toIso8601String().substring(0, 10);
                          setState(() {});
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    TextFieldComponent(
                      label: 'Hora de salida',
                      controller: _departureTimeCtrl,
                      keyboardType: TextInputType.number,
                      formattings: _timeFormatters,
                      suffixIcon: const Icon(Icons.access_time),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed:
                            (_validating || _departureDateCtrl.text.isEmpty)
                                ? null
                                : _sendEditRegister,
                        icon: const Icon(Icons.logout, size: 16),
                        label: const Text('Registrar salida'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _openQrScanner() async {
    if (selectedWorkplace == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => _QrWorkerScanner(
        onScanned: (rawId) {
          Navigator.of(ctx).pop();
          final id = int.tryParse(rawId.trim());
          if (id == null) {
            snackBarFinalErrorFull(context: context, e: 'QR inválido: $rawId');
            return;
          }
          final found = searchItems.firstWhere(
            (i) => i['id'] == id,
            orElse: () => {},
          );
          if (found.isEmpty) {
            snackBarFinalErrorFull(
                context: context,
                e: 'Trabajador no encontrado en este lugar de trabajo');
          } else {
            _onSearchItemSelected(found['showName']?.toString() ?? '');
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final topPadding = MediaQuery.of(context).padding.top;
    final pageHeight = screenHeight - kToolbarHeight - topPadding;

    // En page 0 dejamos que el framework haga el pop real (canPop:true).
    // En page 1 bloqueamos el pop (canPop:false) y volvemos a page 0 nosotros.
    // NO llamamos Navigator.pop() dentro del callback: hacerlo es navegación
    // reentrante y deja el Navigator bloqueado (_debugLocked), provocando un
    // crash al volver a entrar a la página.
    return PopScope(
      canPop: _currentPage == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_currentPage == 1) {
          _goToPage0();
        }
      },
      child: ScaffoldGetAssetsComponent(
        codeTitle: 'Acceso',
        goBack: !(_currentPage == 1),
        padding: 0,
        crossAxisAlignment: CrossAxisAlignment.start,
        listWidgetBaseAppBar: [
          if (_currentPage == 0)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner, color: Colors.white),
              tooltip: 'Escanear QR',
              onPressed: selectedWorkplace != null ? _openQrScanner : null,
            ),
        ],
        widgetList: [
          SizedBox(
            height: pageHeight,
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildPage0(),
                _buildPage1(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Selector con bottom sheet buscable ──────────────────────────────────────

class _SearchSelectorField extends StatelessWidget {
  final String label;
  final String? value;
  final List<Map<String, dynamic>> items;
  final bool enabled;
  final void Function(String) onSelected;

  const _SearchSelectorField({
    required this.label,
    required this.value,
    required this.items,
    required this.enabled,
    required this.onSelected,
  });

  Future<void> _openSheet(BuildContext context) async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SelectorBottomSheet(items: items),
    );
    if (result != null) {
      onSelected(result['showName']?.toString() ?? '');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    final borderColor = enabled
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;
    final labelColor = enabled
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;

    return GestureDetector(
      onTap: enabled ? () => _openSheet(context) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: labelColor),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          suffixIcon: Icon(Icons.arrow_drop_down, color: borderColor),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        isEmpty: !hasValue,
        child: hasValue
            ? Text(value!, overflow: TextOverflow.ellipsis)
            : const SizedBox.shrink(),
      ),
    );
  }
}

// ── Bottom sheet selector de trabajador / equipo ────────────────────────────

class _SelectorBottomSheet extends StatefulWidget {
  final List<Map<String, dynamic>> items;
  const _SelectorBottomSheet({required this.items});

  @override
  State<_SelectorBottomSheet> createState() => _SelectorBottomSheetState();
}

class _SelectorBottomSheetState extends State<_SelectorBottomSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  // 0 = todos, 1 = trabajadores, 2 = equipos
  int _filter = 0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _searchCtrl.text.toLowerCase();
    return widget.items.where((i) {
      if (_filter == 1 && i['type'] != 'worker') return false;
      if (_filter == 2 && i['type'] != 'equipment') return false;
      if (q.isEmpty) return true;
      return (i['showName']?.toString().toLowerCase() ?? '').contains(q);
    }).toList();
  }

  int get _workerCount =>
      widget.items.where((i) => i['type'] == 'worker').length;
  int get _equipCount =>
      widget.items.where((i) => i['type'] == 'equipment').length;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final filtered = _filtered;

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      maxChildSize: 0.95,
      minChildSize: 0.45,
      expand: false,
      builder: (ctx, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(
                  children: [
                    Icon(Icons.manage_search, color: primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Seleccionar',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: primary)),
                          Text(
                            '${widget.items.length} elemento${widget.items.length != 1 ? 's' : ''}',
                            style: TextStyle(
                                fontSize: 11.5, color: Colors.grey.shade500),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.close,
                            size: 18, color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Search field
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Nombre, DNI, empresa, matrícula...',
                    hintStyle:
                        TextStyle(fontSize: 13.5, color: Colors.grey.shade400),
                    prefixIcon: Icon(Icons.search,
                        color: Colors.grey.shade400, size: 20),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear,
                                size: 18, color: Colors.grey),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    contentPadding: const EdgeInsets.symmetric(
                        vertical: 10, horizontal: 14),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade200)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade200)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: primary)),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Type filter chips
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _FilterChip(
                      label: 'Todos',
                      count: widget.items.length,
                      selected: _filter == 0,
                      primary: primary,
                      onTap: () => setState(() => _filter = 0),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Trabajadores',
                      count: _workerCount,
                      selected: _filter == 1,
                      primary: Colors.blue.shade700,
                      onTap: () => setState(() => _filter = 1),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Equipos',
                      count: _equipCount,
                      selected: _filter == 2,
                      primary: Colors.orange.shade700,
                      onTap: () => setState(() => _filter = 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Divider(height: 1),
              // Result count
              if (_searchCtrl.text.isNotEmpty || _filter != 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(children: [
                    Text(
                      '${filtered.length} resultado${filtered.length != 1 ? 's' : ''}',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w500),
                    ),
                  ]),
                ),
              // List
              Expanded(
                child: filtered.isEmpty
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.search_off,
                              size: 48, color: Colors.grey.shade300),
                          const SizedBox(height: 8),
                          Text('Sin resultados',
                              style: TextStyle(
                                  fontSize: 14, color: Colors.grey.shade400)),
                        ],
                      )
                    : ListView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final item = filtered[i];
                          final isWorker = item['type'] == 'worker';
                          return _SelectorItemCard(
                            item: item,
                            isWorker: isWorker,
                            primary: primary,
                            onTap: () => Navigator.of(ctx)
                                .pop<Map<String, dynamic>>(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final Color primary;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color:
              selected ? primary.withValues(alpha: 0.1) : Colors.grey.shade100,
          border: Border.all(
              color: selected ? primary : Colors.grey.shade200,
              width: selected ? 1.5 : 1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? primary : Colors.grey.shade600),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: selected ? primary : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : Colors.grey.shade600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectorItemCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool isWorker;
  final Color primary;
  final VoidCallback onTap;

  const _SelectorItemCard({
    required this.item,
    required this.isWorker,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color typeColor =
        isWorker ? Colors.blue.shade700 : Colors.orange.shade700;
    final Color typeBg = isWorker ? Colors.blue.shade50 : Colors.orange.shade50;

    // Extract display fields
    final String mainName = isWorker
        ? (item['name']?.toString() ?? '')
        : (item['description']?.toString() ?? '');
    final String business = item['business']?.toString() ?? '';
    final String secondary = isWorker
        ? (item['dni']?.toString() ?? '')
        : (item['serial_number']?.toString() ?? '');
    final String tertiary = isWorker
        ? ''
        : '${item['brand'] ?? ''}${item['model'] != null ? ' · ${item['model']}' : ''}'
            .trim();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Type icon
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: typeBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isWorker ? Icons.person : Icons.directions_car,
                size: 20,
                color: typeColor,
              ),
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Type badge + name
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: typeBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          isWorker ? 'Trabajador' : 'Equipo',
                          style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: typeColor,
                              letterSpacing: 0.3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (mainName.isNotEmpty)
                    Text(
                      mainName,
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (secondary.isNotEmpty)
                        _InfoTag(
                            icon:
                                isWorker ? Icons.badge_outlined : Icons.qr_code,
                            text: secondary),
                      if (business.isNotEmpty)
                        _InfoTag(icon: Icons.business_outlined, text: business),
                      if (tertiary.isNotEmpty)
                        _InfoTag(icon: Icons.info_outline, text: tertiary),
                    ],
                  ),
                ],
              ),
            ),
            // Chevron
            Icon(Icons.chevron_right, size: 18, color: Colors.grey.shade300),
          ],
        ),
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoTag({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 11, color: Colors.grey.shade400),
        const SizedBox(width: 3),
        Text(text,
            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600)),
      ],
    );
  }
}

// ── QR scanner modal para leer ID de trabajador ─────────────────────────────

class _QrWorkerScanner extends StatefulWidget {
  final void Function(String rawId) onScanned;
  const _QrWorkerScanner({required this.onScanned});

  @override
  State<_QrWorkerScanner> createState() => _QrWorkerScannerState();
}

class _QrWorkerScannerState extends State<_QrWorkerScanner> {
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'cae_qr');
  QRViewController? _ctrl;
  bool _scanned = false;

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  void _onQrCreated(QRViewController ctrl) {
    _ctrl = ctrl;
    ctrl.scannedDataStream.listen((data) {
      if (_scanned) return;
      final code = data.code?.trim() ?? '';
      if (code.isEmpty) return;
      _scanned = true;
      _ctrl?.pauseCamera();
      widget.onScanned(code);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Escanear QR del trabajador',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 280,
                child: QRView(
                  key: _qrKey,
                  onQRViewCreated: _onQrCreated,
                  onPermissionSet: (ctrl, granted) {
                    if (!granted && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Permiso de cámara denegado')),
                      );
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                _scanned = false;
                _ctrl?.resumeCamera();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Reescanear'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Helper widgets ──────────────────────────────────────────────────────────

class _CaeInfoChip extends StatelessWidget {
  final String label;
  final String value;
  const _CaeInfoChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 12, color: Colors.black87),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(
                fontWeight: FontWeight.w500, color: Colors.black54),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _CaeDocRow extends StatelessWidget {
  final String name;
  final bool ok;
  const _CaeDocRow({required this.name, required this.ok});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: ok ? Colors.green.shade50 : Colors.red.shade50,
        border:
            Border.all(color: ok ? Colors.green.shade200 : Colors.red.shade200),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(children: [
        Icon(ok ? Icons.check_circle_outline : Icons.cancel_outlined,
            size: 15, color: ok ? Colors.green.shade700 : Colors.red.shade700),
        const SizedBox(width: 8),
        Expanded(
          child: Text(name,
              style:
                  const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
        ),
      ]),
    );
  }
}

// ── Formateador de hora militar HH:MM ───────────────────────────────────────
// Solo dígitos, inserta los ":" automáticamente y limita los valores para que
// la hora quede entre 00-23 y los minutos entre 00-59 mientras se escribe.
class _MilitaryTimeInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final bool isAdding = newValue.text.length >= oldValue.text.length;

    // Solo dígitos, máximo 4 (HHMM)
    String digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 4) digits = digits.substring(0, 4);

    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      int d = int.parse(digits[i]);
      if (i == 0) {
        // Primer dígito de la hora: 0-2
        if (d > 2) d = 2;
        buffer.write(d);
      } else if (i == 1) {
        // Segundo dígito de la hora: si la decena es 2, máximo 3 (→ 23)
        final tens = int.parse(buffer.toString()[0]);
        if (tens == 2 && d > 3) d = 3;
        buffer.write(d);
      } else if (i == 2) {
        // Primer dígito de los minutos: 0-5
        if (d > 5) d = 5;
        buffer.write(d);
      } else {
        buffer.write(d);
      }
    }

    String out = buffer.toString();
    if (out.length >= 3) {
      out = '${out.substring(0, 2)}:${out.substring(2)}';
    } else if (out.length == 2 && isAdding) {
      // Auto-inserta ":" tras la hora al escribir (no al borrar)
      out = '$out:';
    }

    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}
