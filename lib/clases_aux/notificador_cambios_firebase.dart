import 'dart:async';

import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

class NotificadorCambiosFirebase {
  static StreamSubscription<DocumentSnapshot>? _suscripcion;
  static int _ultimoTimestampProcesado = DateTime.now().millisecondsSinceEpoch;
  static bool _dialogoVisible = false;

  /// 1. Llama a este método cada vez que el usuario modifique, cree o elimine una lista en el servidor
  static Future<void> notificarCambioLista({
    required int idlistas,
    required String nombreLista,
    required String tipoCambio, // 'tono', 'edicion', 'nueva', 'eliminada'
  }) async {
    try {
      final int ahora = DateTime.now().millisecondsSinceEpoch;
      _ultimoTimestampProcesado =
          ahora; // Evita que este mismo dispositivo se auto-notifique
      final usuario = await SesionUsuario.obtenerUsuarioActual() ?? 'Un editor';

      await FirebaseFirestore.instance
          .collection('avisos_sincronizacion')
          .doc('ultima_modificacion')
          .set({
            'idlistas': idlistas,
            'nombreLista': nombreLista,
            'tipoCambio': tipoCambio,
            'usuario': usuario,
            'timestamp': ahora,
          });
    } catch (_) {
      // Si no hay internet o falla Firebase, no interrumpe el flujo normal de la app
    }
  }

  /// 2. Inicia la escucha en tiempo real (llámalo en initState de main.dart)
  static void iniciarEscucha({
    required BuildContext Function() obtenerContexto,
    required Future<void> Function() onSincronizarSolicitado,
  }) {
    _suscripcion?.cancel();

    _suscripcion = FirebaseFirestore.instance
        .collection('avisos_sincronizacion')
        .doc('ultima_modificacion')
        .snapshots()
        .listen((snapshot) async {
          if (!snapshot.exists) return;
          final data = snapshot.data();
          if (data == null) return;

          final int ts = (data['timestamp'] ?? 0) as int;
          // Ignora cambios anteriores a abrir la app o cambios hechos por este mismo dispositivo
          if (ts <= _ultimoTimestampProcesado) return;
          _ultimoTimestampProcesado = ts;

          final int idListaModificada = (data['idlistas'] ?? 0) as int;
          final String nombreLista = (data['nombreLista'] ?? 'una lista')
              .toString();
          final String autorCambio = (data['usuario'] ?? 'Alguien').toString();

          // Verifica si este dispositivo tiene esa lista en su SQLite local (o si es nueva/eliminada)
          final listasLocales = await BaseDatosLocal.instancia
              .consultarListasDisponibles();
          final bool laTieneEnLocal = listasLocales.any(
            (l) => l.idlistas == idListaModificada,
          );

          final String tipo = (data['tipoCambio'] ?? '').toString();
          if (!laTieneEnLocal && tipo != 'nueva' && tipo != 'eliminada') return;

          final ctx = obtenerContexto();
          if (!ctx.mounted || _dialogoVisible) return;

          _dialogoVisible = true;
          final bool? aceptar = await showDialog<bool>(
            context: ctx,
            builder: (dialogCtx) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.sync_problem_rounded, color: Colors.orange),
                  SizedBox(width: 8),
                  Expanded(child: Text('Cambios en una lista')),
                ],
              ),
              content: Text(
                '$autorCambio modificó la lista "$nombreLista".\n\n¿Deseas sincronizar los cambios ahora?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx, false),
                  child: const Text('Más tarde'),
                ),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(dialogCtx, true),
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sincronizar'),
                ),
              ],
            ),
          );
          _dialogoVisible = false;

          if (aceptar == true) {
            await onSincronizarSolicitado();
          }
        });
  }

  static void detenerEscucha() {
    _suscripcion?.cancel();
  }
}
