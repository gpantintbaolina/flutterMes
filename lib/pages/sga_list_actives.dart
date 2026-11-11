import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/components/button_filled_icon_text_component.dart';
import 'package:flutter_application_1/final/error_message.dart';
import 'package:flutter_application_1/final/snack_bar.dart';
import 'package:flutter_application_1/hooks/nfc.dart';
import 'package:flutter_application_1/interfaces_frontend/colors_cards.dart';
import 'package:flutter_application_1/pages/mes_data_table_page.dart';
import 'package:flutter_application_1/services/httpClient.dart';
import 'package:flutter_application_1/services/sga_my_warehouses.dart';
import 'package:flutter_application_1/components/select_component.dart';
import 'package:flutter_application_1/components/text_field_component.dart';

class SgaListActives extends StatefulWidget {
  const SgaListActives({super.key});

  @override
  State<SgaListActives> createState() => _SgaListActivesState();
}

class _SgaListActivesState extends State<SgaListActives> {
  bool reloder = false;
  bool staffLoading = true;
  bool isReading = false;
  int? selectedStaffId;
  List<Map<String, dynamic>> staffList = [];

  // Selector desde API
  bool _loadingOptions = false;
  Map currentActive = {};
  List<dynamic> _apiOptions = [];
  dynamic _selectedOption;
  dynamic _step1Warehouse;
  final TextEditingController _notesCtrl = TextEditingController();
  dynamic _selectedAuths2UserId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadStaff();
      _fetchOptions();
    });
  }

  Future<void> _loadStaff() async {
    if (mounted) {
      setState(() {
        staffLoading = true;
      });
    }
    try {
      final response = await GetHttpClientCustom().getDio(
        context: context,
        loader: false,
        urlPath: 'api/v1/personal/staff/list',
      );
      final register = response['data'];
      final List<Map<String, dynamic>> normalized = [];
      if (register is List) {
        for (final element in register) {
          if (element is Map) {
            normalized.add(Map<String, dynamic>.from(element));
          }
        }
      }
      if (mounted) {
        setState(() {
          staffList = normalized;
        });
      }
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            errorMessage(e)?.toString() ?? 'Error desconocido'));
      }
    } finally {
      if (mounted) {
        setState(() {
          staffLoading = false;
        });
      }
    }
  }

  Future<void> _fetchOptions() async {
    setState(() => _loadingOptions = true);
    try {
      final res = await GetHttpClientCustom().getDio(
        context: context,
        urlPath: kSgaMyWarehousesPath,
      );
      final data = (res is Map && res['data'] is List)
          ? res['data']
          : (res is List ? res : []);
      setState(() {
        _apiOptions = data;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('No se pudieron cargar las opciones'),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingOptions = false);
    }
  }

  List<DropdownMenuItem> _buildItems(List opts) {
    return opts.map((o) {
      if (o is Map) {
        final val = o['id'] ?? o['value'] ?? o['code'] ?? o;
        final label =
            (o['name'] ?? o['label'] ?? o['description'] ?? o['title'] ?? o)
                .toString();
        return DropdownMenuItem(value: val, child: Text(label));
      }
      return DropdownMenuItem(value: o, child: Text(o.toString()));
    }).toList();
  }

  // api/v1/personal/staff/1
  handleUpdateStaff(Map staff) async {
    if (selectedStaffId == null) return;
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        loader: true,
        urlPath: 'api/v1/personal/staff/$selectedStaffId',
        jsonData: FormData.fromMap({
          ...staff,
          '_method': 'PUT',
        }),
      );
      if (mounted) {
        snackBarFinalSucessFull(
            context: context, e: 'Tarjeta vinculada a la persona');
        Navigator.of(context).pop();
      }
      _loadStaff();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            errorMessage(e)?.toString() ?? 'Error desconocido'));
      }
    }
  }

  handleTakeActive(Map staff) async {
    try {
      await GetHttpClientCustom().postDio(
        context: context,
        loader: true,
        urlPath: 'api/v1/sga/sgaAssets/assign',
        jsonData: FormData.fromMap({
          'sgaAsset_id': currentActive['id'] ?? currentActive['gp_id'],
          // El backend guarda en staff_id un USUARIO (auths2_users), no la ficha de
          // personal. Enviar staff['id'] asignaba el activo al usuario que
          // casualmente tuviera ese mismo id (p. ej. "Emilio").
          'staff_id': staff['auths2_user_id'],
          'location_id': currentActive['location_id'],
          'notes': '',
        }),
      );
      if (mounted) {
        snackBarFinalSucessFull(
            context: context,
            e: 'Activo entregado a ${staff['fullname'] ?? 'la persona'}');
        Navigator.of(context).pop();
        setState(() {
          reloder = !reloder;
        });
      }
      _loadStaff();
    } on DioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(
            errorMessage(e)?.toString() ?? 'Error desconocido'));
      }
    }
  }

  Future<void> _handleReadTag() async {
    if (selectedStaffId == null) return;
    if (mounted) {
      setState(() {
        isReading = true;
      });
    }
    try {
      final available = await isNfcAvailable();
      if (!available) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('NFC no está disponible en este dispositivo'),
        );
        return;
      }
      final tagId = await tagToRead();
      final staff =
          staffList.firstWhere((element) => element['id'] == selectedStaffId);
      staff['mifare_card'] = tagId;
      // remove a key from staff
      staff.remove('sensitivities');
      staff.remove('specialities');

      handleUpdateStaff(staff);
    } catch (e) {
      final message = e is DioException
          ? (errorMessage(e)?.toString() ?? 'Error desconocido')
          : e.toString();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(message));
      }
    } finally {
      if (mounted) {
        setState(() {
          isReading = false;
        });
      }
    }
  }

  Future<void> _openAssignLocationDialog(Map element) async {
    _notesCtrl.clear();
    setState(() {
      _step1Warehouse = sgaDefaultWarehouseId(_apiOptions);
    });
    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setStateDialog) {
          return AlertDialog(
            // Llama a sgaAssets/return: el activo deja de estar asignado a una persona
            // y vuelve al almacén elegido. Antes se titulaba "Asignar Ubicación".
            title: Text(
                'Devolver activo${element['name'] != null ? ': ${element['name']}' : ''}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    element['assigned_staff'] != null
                        ? 'El activo deja de estar asignado a ${element['assigned_staff']['fullName'] ?? 'la persona'} y vuelve al almacén que elijas.'
                        : 'El activo vuelve al almacén que elijas.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  SelectComponent(
                    label: 'Almacén al que se devuelve *',
                    items: _buildItems(_apiOptions),
                    value: _step1Warehouse,
                    onChanged: _apiOptions.isEmpty
                        ? null
                        : (v) {
                            setStateDialog(() {
                              _step1Warehouse = v;
                              _selectedOption = null;
                            });
                          },
                  ),
                  if (_apiOptions.isEmpty) const SgaNoWarehouseNotice(),
                  const SizedBox(height: 12),
                  TextFieldComponent(
                    label: 'Notas claves',
                    controller: _notesCtrl,
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: _step1Warehouse == null
                    ? null
                    : () async {
                        try {
                          await GetHttpClientCustom().postDio(
                            context: context,
                            urlPath: 'api/v1/sga/sgaAssets/return',
                            jsonData: FormData.fromMap({
                              'sgaAsset_id': element['id'] ?? element['gp_id'],
                              'location_id': _step1Warehouse,
                              'notes': _notesCtrl.text.trim(),
                            }),
                          );
                          if (mounted) {
                            snackBarFinalSucessFull(
                                context: context,
                                e: 'Activo devuelto al almacén');
                            Navigator.of(ctx).pop();
                            setState(() {
                              reloder = !reloder;
                            });
                          }
                        } on DioException catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              snackBarFinalError(errorMessage(e)?.toString() ??
                                  'Error desconocido'),
                            );
                          }
                        }
                      },
                child: const Text('Devolver activo'),
              ),
            ],
          );
        });
      },
    );
  }

  Future<void> _handleReadTagFindStaff() async {
    if (mounted) {
      setState(() {
        isReading = true;
      });
    }
    try {
      final available = await isNfcAvailable();
      if (!available) {
        ScaffoldMessenger.of(context).showSnackBar(
          snackBarFinalError('NFC no está disponible en este dispositivo'),
        );
        return;
      }
      final tagId = await tagToRead();
      print('Read tagId: $tagId');
      Map<String, dynamic>? found;
      for (final s in staffList) {
        final card = s['mifare_card']?.toString();
        if (card != null && card == tagId.toString()) {
          found = s;
          break;
        }
      }
      if (found == null) {
        if (mounted) {
          Navigator.of(context).pop(); // Close bottom sheet
          ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalError('No se encontró personal para esta tarjeta'),
          );
        }
        return;
      }
      if (found['auths2_user_id'] != null) {
        // Call API to get staff details
        handleTakeActive(found);
      } else {
        if (mounted) {
          Navigator.of(context).pop(); // Close bottom sheet
          ScaffoldMessenger.of(context).showSnackBar(
            snackBarFinalError('El personal no tiene Usuario asignado'),
          );
        }
        return;
      }
    } catch (e) {
      final message = e is DioException
          ? (errorMessage(e)?.toString() ?? 'Error desconocido')
          : e.toString();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(snackBarFinalError(message));
      }
    } finally {
      if (mounted) {
        setState(() {
          isReading = false;
        });
      }
    }
  }

  void _openNfcBottomSheet() {
    _selectedAuths2UserId = null;
    if (mounted)
      setState(() {
        _selectedAuths2UserId = null;
      });
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(builder: (ctx, setStateSheet) {
          final staffDropdownItems = <DropdownMenuItem<int>>[];
          for (final staff in staffList) {
            final id = staff['id'];
            final staffId = id is int ? id : int.tryParse(id?.toString() ?? '');
            if (staffId == null) continue;
            final fullName = staff['fullname'] ??
                '${staff['first_name'] ?? ''} ${staff['last_name'] ?? ''}'
                    .trim();
            final label = fullName.isNotEmpty ? fullName : 'Persona';
            staffDropdownItems.add(DropdownMenuItem<int>(
              value: staffId,
              child: Text(label),
            ));
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 24,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Vincular tarjeta MIFARE a una persona',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Elige la persona y acerca su tarjeta: a partir de ahora esa tarjeta la identificará al entregarle activos.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                SelectComponent(
                  label: 'Personal *',
                  items: staffDropdownItems,
                  value: selectedStaffId,
                  onChanged: (v) {
                    setStateSheet(() {
                      selectedStaffId = v;
                    });
                  },
                ),
                if (staffLoading)
                  const SizedBox(
                    height: 72,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (staffDropdownItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'No hay personal disponible en este momento.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),

                // if (_selectedAuths2UserId != null) ...[
                //   const SizedBox(height: 12),
                //   Text('auths2_user_id: ' + _selectedAuths2UserId.toString()),
                // ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: selectedStaffId != null
                      ? () async {
                          await _handleReadTag();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: isReading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 12),
                            Text('Esperando tarjeta...'),
                          ],
                        )
                      : const Text('Leer tarjeta MIFARE'),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        });
      },
    );
  }

  void asignPersonal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(builder: (ctx, setStateSheet) {
          final staffDropdownItems = <DropdownMenuItem<int>>[];
          for (final staff in staffList) {
            final id = staff['id'];
            final staffId = id is int ? id : int.tryParse(id?.toString() ?? '');
            if (staffId == null) continue;
            final fullName = staff['fullname'] ??
                '${staff['first_name'] ?? ''} ${staff['last_name'] ?? ''}'
                    .trim();
            final label = fullName.isNotEmpty ? fullName : 'Persona';
            staffDropdownItems.add(DropdownMenuItem<int>(
              value: staffId,
              child: Text(label),
            ));
          }

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 24,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Entregar activo${currentActive['name'] != null ? ': ${currentActive['name']}' : ''}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'Acerca la tarjeta MIFARE de la persona que recibe el activo. Quedará asignado a ella.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (staffLoading)
                  const SizedBox(
                    height: 72,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (staffDropdownItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'No hay personal disponible en este momento.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),

                // if (_selectedAuths2UserId != null) ...[
                //   const SizedBox(height: 12),
                //   Text('auths2_user_id: ' + _selectedAuths2UserId.toString()),
                // ],
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _handleReadTagFindStaff,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: isReading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 12),
                            Text('Esperando tarjeta...'),
                          ],
                        )
                      : const Text('Leer tarjeta MIFARE'),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        });
      },
    );
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MesDataTablePage(
      codeTitle: 'Intercambio de activos NFC',
      urlGet: 'api/v1/sga/sgaAssets',
      reload: reloder,
      longstring: 50,
      coloring: ColorsCards(key: '#gp_state', colors: {
        'Activo ocupado': Colors.orange,
        'Activo disponible': Colors.purple,
      }),
      widgetsAppbar: [
        IconButton(
          icon: Icon(
            Icons.person_add,
            color: Theme.of(context).colorScheme.onPrimary,
          ),
          onPressed: _openNfcBottomSheet,
        ),
      ],
      onClick: (element) async {
        try {
          await isNfcAvailable();
          await tagToRead();
        } catch (e) {
          print(e);
        }
      },
      format: (element) {
        final status = (element['location_id'] == null &&
                element['assigned_staff'] == null) ||
            element['assigned_staff'] != null;
        return {
          'gp_id': element?['id'] ?? '',
          'Activo': element['name'] ?? '',
          'Descripción corta': element['description'] ?? '',
          'Pesonal asignado': element['assigned_staff'] != null
              ? (element['assigned_staff']['fullName'] ?? 'Sin asignar')
              : 'Sin asignar',
          // 'Número de serie': element['serial_number'] ?? '',
          // 'Personal asignado': element['assigned_staff']['fullName'] ?? '',
          // 'Ubicación': element['location']['name'] ?? '',
          // 'Codigo NFC': element['code'] ?? '',
          '#gp_state': status ? 'Activo ocupado' : 'Activo disponible',
          'Acciones': status
              ? ButtonFilledIconTextComponent(
                  iconAlignment: IconAlignment.start,
                  color: Theme.of(context).colorScheme.primary,
                  styles: ButtonStyle(
                    backgroundColor: WidgetStatePropertyAll(Colors.white),
                  ),
                  onPressed: () {
                    _openAssignLocationDialog(element);
                  },
                  textContent: 'Devolver activo',
                  icon: Icons.assignment_return)
              : ButtonFilledIconTextComponent(
                  iconAlignment: IconAlignment.start,
                  color: Theme.of(context).colorScheme.primary,
                  styles: ButtonStyle(
                    backgroundColor: WidgetStatePropertyAll(Colors.white),
                  ),
                  onPressed: () {
                    setState(() {
                      currentActive = element;
                    });
                    asignPersonal();
                  },
                  textContent: 'Asignar a Personal',
                  icon: Icons.person_add,
                )
        };
      },
    );
  }
}
