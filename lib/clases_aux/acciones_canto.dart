import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class AccionesCanto {
  static const List<String> tonosDisponibles = [
    'C',
    'C#',
    'Db',
    'D',
    'D#',
    'Eb',
    'E',
    'F',
    'F#',
    'Gb',
    'G',
    'G#',
    'Ab',
    'A',
    'A#',
    'Bb',
    'B',
    'Cm',
    'C#m',
    'Dm',
    'D#m',
    'Ebm',
    'Em',
    'Fm',
    'F#m',
    'Gm',
    'G#m',
    'Am',
    'A#m',
    'Bbm',
    'Bm',
  ];

  static Future<void> mostrarDialogoAgregarALista({
    required BuildContext context,
    required Canto canto,
    required WebViewController Function() obtenerWebController,
    required void Function(Completer<String> completer) registrarCompleter,
    required void Function(bool cargando) onEstadoCarga,
    String? tonoPreseleccionado,
  }) async {
    final puedeEditar = await SesionUsuario.puedeEditar();
    if (!context.mounted) return;

    if (!puedeEditar) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Inicia sesión con una cuenta de editor para agregar cantos',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final listas = await BaseDatosLocal.instancia.consultarListasDisponibles();
    if (!context.mounted) return;

    if (listas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No hay listas disponibles. Crea una nueva primero.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String tonoElegido = tonoPreseleccionado ?? canto.tono;
    final listaTonos = List<String>.from(tonosDisponibles);
    if (!listaTonos.contains(tonoElegido)) {
      listaTonos.insert(0, tonoElegido);
    }

    final bool usarLatina = ConfiguracionApp.notacionLatinaNotifier.value;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                'Agregar "${canto.titulo}"',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Selector de tono antes de elegir la lista
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Tono a tocar:',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        DropdownButton<String>(
                          value: tonoElegido,
                          items: listaTonos.map((t) {
                            return DropdownMenuItem<String>(
                              value: t,
                              child: Text(
                                TransportadorTonos.formatearNotacion(
                                  t,
                                  usarLatina: usarLatina,
                                ),
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (nuevo) {
                            if (nuevo != null) {
                              setDialogState(() => tonoElegido = nuevo);
                            }
                          },
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 4),
                    const Text(
                      'Selecciona la lista:',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.5,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 250,
                      child: ListView.separated(
                        itemCount: listas.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final lista = listas[idx];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              lista.nombreLista,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text('Fecha: ${lista.fechaCulto}'),
                            trailing: const Icon(
                              Icons.add_circle,
                              color: Colors.green,
                            ),
                            onTap: () async {
                              Navigator.pop(ctx);
                              await _ejecutarGuardadoRemotoYLocal(
                                context: context,
                                idlistas: lista.idlistas,
                                nombreLista: lista.nombreLista,
                                idcantos: canto.idcantos,
                                tonoTocar: tonoElegido,
                                obtenerWebController: obtenerWebController,
                                registrarCompleter: registrarCompleter,
                                onEstadoCarga: onEstadoCarga,
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancelar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  static Future<void> _ejecutarGuardadoRemotoYLocal({
    required BuildContext context,
    required int idlistas,
    required String nombreLista,
    required int idcantos,
    required String tonoTocar,
    required WebViewController Function() obtenerWebController,
    required void Function(Completer<String> completer) registrarCompleter,
    required void Function(bool cargando) onEstadoCarga,
  }) async {
    onEstadoCarga(true);

    final tonoMostrar = TransportadorTonos.formatearNotacion(
      tonoTocar,
      usarLatina: ConfiguracionApp.notacionLatinaNotifier.value,
    );

    try {
      // 1. Si es una lista local (ID negativo), guardamos directo en SQLite sin red
      if (idlistas < 0) {
        final cantosActuales = await BaseDatosLocal.instancia
            .consultarCantosDeLista(idlistas);
        final int nuevoOrden = cantosActuales.length + 1;
        final int idServicioTemporal = -DateTime.now().millisecondsSinceEpoch;

        await BaseDatosLocal.instancia.agregarCantoAListaLocal(
          idservicios: idServicioTemporal,
          idlistas: idlistas,
          idcantos: idcantos,
          tonoTocar: tonoTocar,
          orden: nuevoOrden,
        );

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Agregado a lista local "$nombreLista" en tono $tonoMostrar',
            ),
            backgroundColor: Colors.green,
          ),
        );
        return;
      }

      if (!await SincronizadorApp.hayConexionInternet()) {
        throw Exception('Sin conexión a internet');
      }

      // 2. Si es una lista del servidor (ID > 0), intentamos enviarlo a InfinityFree
      final ctrl = obtenerWebController();
      try {
        await ctrl.runJavaScript('document.body.innerText = "";');
      } catch (_) {}

      final completer = Completer<String>();
      registrarCompleter(completer);

      final uri = Uri.https(
        'alabanzamontesion.gt.tc',
        '/alabanza/includes/php/api_guardar_lista.php',
        {
          'accion': 'agregar',
          'idlistas': idlistas.toString(),
          'idcantos': idcantos.toString(),
          'tonoTocar': tonoTocar,
          'i': '1',
        },
      );

      await ctrl.loadRequest(uri);
      final respStr = await completer.future.timeout(
        const Duration(seconds: 12),
      );
      final respJson = json.decode(respStr);

      if (respJson['success'] == true) {
        final int idservicios =
            int.tryParse(respJson['idservicios'].toString()) ?? 0;
        final int orden = int.tryParse(respJson['orden'].toString()) ?? 1;

        await BaseDatosLocal.instancia.agregarCantoAListaLocal(
          idservicios: idservicios,
          idlistas: idlistas,
          idcantos: idcantos,
          tonoTocar: tonoTocar,
          orden: orden,
        );

        await NotificadorCambiosFirebase.notificarCambioLista(
          idlistas: idlistas,
          nombreLista: nombreLista,
          tipoCambio: 'edicion',
        );

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Agregado a "$nombreLista" en tono $tonoMostrar'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception(respJson['message'] ?? 'No se pudo agregar el canto');
      }
    } catch (e) {
      // 3. Si falló por falta de internet en una lista existente, lo guardamos localmente
      final cantosActuales = await BaseDatosLocal.instancia
          .consultarCantosDeLista(idlistas);
      final int nuevoOrden = cantosActuales.length + 1;
      final int idServicioTemporal = -DateTime.now().millisecondsSinceEpoch;

      await BaseDatosLocal.instancia.agregarCantoAListaLocal(
        idservicios: idServicioTemporal,
        idlistas: idlistas,
        idcantos: idcantos,
        tonoTocar: tonoTocar,
        orden: nuevoOrden,
      );

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sin internet: "$nombreLista" actualizada localmente ($tonoMostrar)',
          ),
          backgroundColor: Colors.orange,
        ),
      );
    } finally {
      onEstadoCarga(false);
    }
  }
}
