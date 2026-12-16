import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:alabanza_monte_sion/clases_aux/webview_linux_bridge.dart';

class SincronizadorApp {
  static bool _sincronizandoActualmente = false;

  static Future<bool> sincronizarTodo(BuildContext context) async {
    if (_sincronizandoActualmente) return false;
    _sincronizandoActualmente = true;

    final messenger = ScaffoldMessenger.of(context);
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
}
