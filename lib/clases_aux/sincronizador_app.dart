import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class SincronizadorApp {
  static Future<bool> sincronizarTodo(BuildContext context) async {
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
      await controller.loadRequest(Uri.parse('https://https://alabanzamontesion.gt.tc/alabanza/includes/php/'));
      return completerActual!.future.timeout(const Duration(seconds: 20));
    }

    try {
      final jsonCantos = await descargarEndpoint('api_cantos.php');
      await BaseDatosLocal.instancia.guardarCantosDesdeApi(jsonCantos);

      final jsonEtiquetas = await descargarEndpoint('api_etiquetas.php');
      await BaseDatosLocal.instancia.guardarEtiquetasDesdeApi(jsonEtiquetas);

      final jsonListas = await descargarEndpoint('api_listas.php');
      await BaseDatosLocal.instancia.guardarListasDesdeApi(jsonListas);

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
    }
  }
}
