import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class SincronizadorApp {
  static bool _sincronizandoActualmente = false;

  static Future<bool> sincronizarTodo(BuildContext context) async {
    if (_sincronizandoActualmente) return false;
    _sincronizandoActualmente = true;

    final messenger = ScaffoldMessenger.of(context);

    if (!await hayConexionInternet()) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Sin conexión a internet'),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
      _sincronizandoActualmente = false;
      return false;
    }

    Completer<String>? completerActual;

    final controller = WebViewController();
    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) async {
            if (completerActual == null || completerActual!.isCompleted) return;
            try {
              final raw = await controller.runJavaScriptReturningResult(
                'document.body.innerText',
              );
              String texto = raw.toString();
              if (texto.startsWith('"') && texto.endsWith('"')) {
                texto = jsonDecode(texto);
              }
              if ((texto.trim().startsWith('[') ||
                      texto.trim().startsWith('{')) &&
                  !completerActual!.isCompleted) {
                completerActual!.complete(texto);
              }
            } catch (_) {}
          },
        ),
      );

    Future<String> descargarEndpoint(String ruta) async {
      try {
        await controller.runJavaScript('document.body.innerText = "";');
      } catch (_) {}

      completerActual = Completer<String>();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uri = Uri.https(
        'alabanzamontesion.gt.tc',
        '/alabanza/includes/php/$ruta',
        {'t': '$timestamp'},
      );

      await controller.loadRequest(uri);

      // Respaldo de lectura activa por si iOS/Android no dispara onPageFinished en segundo plano
      final timerSondeo = Timer.periodic(const Duration(milliseconds: 600), (
        t,
      ) async {
        if (completerActual == null || completerActual!.isCompleted) {
          t.cancel();
          return;
        }
        try {
          final raw = await controller.runJavaScriptReturningResult(
            'document.body.innerText',
          );
          String texto = raw.toString();
          if (texto.startsWith('"') && texto.endsWith('"')) {
            texto = jsonDecode(texto);
          }
          if ((texto.trim().startsWith('[') || texto.trim().startsWith('{')) &&
              !completerActual!.isCompleted) {
            t.cancel();
            completerActual!.complete(texto);
          }
        } catch (_) {}
      });

      try {
        return await completerActual!.future.timeout(
          const Duration(seconds: 25),
        );
      } finally {
        timerSondeo.cancel();
      }
    }

    try {
      final jsonCantos = await descargarEndpoint('api_cantos.php');
      await BaseDatosLocal.instancia.guardarCantosDesdeApi(jsonCantos);
      await Future.delayed(const Duration(milliseconds: 150));

      final jsonEtiquetas = await descargarEndpoint('api_etiquetas.php');
      await BaseDatosLocal.instancia.guardarEtiquetasDesdeApi(jsonEtiquetas);
      await Future.delayed(const Duration(milliseconds: 150));

      final jsonListas = await descargarEndpoint('api_listas.php');
      await BaseDatosLocal.instancia.guardarListasDesdeApi(jsonListas);
      await Future.delayed(const Duration(milliseconds: 150));

      final jsonServicios = await descargarEndpoint('api_servicios.php');
      await BaseDatosLocal.instancia.guardarServiciosDesdeApi(jsonServicios);

      if (context.mounted) {
        await verificarYSubirListasLocales(context, (Uri uri) async {
          try {
            await controller.runJavaScript('document.body.innerText = "";');
          } catch (_) {}
          completerActual = Completer<String>();
          await controller.loadRequest(uri);
          return completerActual!.future.timeout(const Duration(seconds: 25));
        });
      }

      messenger.showSnackBar(
        const SnackBar(
          content: Text('Datos sincronizados correctamente'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
      return true;
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('No se pudo sincronizar: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    } finally {
      _sincronizandoActualmente = false;
    }
  }

  static Future<void> verificarYSubirListasLocales(
    BuildContext context,
    Future<String> Function(Uri uri) ejecutarPeticion,
  ) async {
    final pendientes = await BaseDatosLocal.instancia
        .consultarListasPendientesSubir();
    if (pendientes.isEmpty || !context.mounted) return;

    final puedeEditar = await SesionUsuario.puedeEditar();
    if (!puedeEditar) return;

    for (final lista in pendientes) {
      if (!context.mounted) break;

      final bool? deseaSubir = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Lista local detectada'),
          content: Text(
            'Tienes la lista "${lista.nombreLista}" (${lista.fechaCulto}) guardada solo en este dispositivo.\n\n¿Deseas subirla ahora a la base de datos?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Más tarde'),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.cloud_upload_rounded),
              label: const Text('Subir a la BD'),
            ),
          ],
        ),
      );

      if (deseaSubir == true) {
        final cantos = await BaseDatosLocal.instancia.consultarCantosDeLista(
          lista.idlistas,
        );
        final cantosPayload = cantos
            .map(
              (c) => {'idcantos': c.canto.idcantos, 'tonoTocar': c.tonoTocar},
            )
            .toList();

        final uri = Uri.https(
          'alabanzamontesion.gt.tc',
          '/alabanza/includes/php/api_guardar_lista.php',
          {
            'accion': 'crear',
            'nombreLista': lista.nombreLista,
            'fechaCulto': lista.fechaCulto,
            'usuario': lista.usuario,
            'visibilidad': lista.visibilidad.toString(),
            'cantos': jsonEncode(cantosPayload),
            'i': '1',
          },
        );

        final respStr = await ejecutarPeticion(uri);
        final respJson = jsonDecode(respStr);

        if (respJson['success'] == true) {
          final int nuevoId = int.parse(respJson['idlistas'].toString());
          await BaseDatosLocal.instancia.guardarNuevaListaLocal(
            idlistas: nuevoId,
            nombreLista: lista.nombreLista,
            fechaCulto: lista.fechaCulto,
            usuario: lista.usuario,
            visibilidad: lista.visibilidad,
            cantosConTono: cantosPayload,
          );
          await BaseDatosLocal.instancia.eliminarListaTemporalLocal(
            lista.idlistas,
          );

          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('"${lista.nombreLista}" subida correctamente'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
      }
    }

    final cantosExtra = await BaseDatosLocal.instancia
        .consultarCantosPendientesEnListasRemotas();
    for (final item in cantosExtra) {
      if (!context.mounted) break;
      final uri = Uri.https(
        'alabanzamontesion.gt.tc',
        '/alabanza/includes/php/api_guardar_lista.php',
        {
          'accion': 'agregar',
          'idlistas': item['idlistas'].toString(),
          'idcantos': item['idcantos'].toString(),
          'tonoTocar': item['tonoTocar'].toString(),
          'i': '1',
        },
      );
      final respStr = await ejecutarPeticion(uri);
      final respJson = jsonDecode(respStr);
      if (respJson['success'] == true) {
        final db = await BaseDatosLocal.instancia.database;
        await db.delete(
          'servicios',
          where: 'idservicios = ?',
          whereArgs: [item['idservicios']],
        );
      }
    }
  }

  static Future<bool> hayConexionInternet() async {
    try {
      final result = await InternetAddress.lookup('alabanzamontesion.gt.tc')
          .timeout(const Duration(seconds: 2));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
}
