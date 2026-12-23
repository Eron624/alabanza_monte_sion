import 'dart:async';

import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

class NotificadorCambiosFirebase {
  static StreamSubscription<DocumentSnapshot>? _suscripcion;
  static int _ultimoTimestampProcesado = DateTime.now().millisecondsSinceEpoch;
  static bool _bannerVisible = false;

  // Guarda en memoria el último aviso por ID de lista para detectarlo al entrar después
  static final Map<int, Map<String, dynamic>> _avisosPendientesPorLista = {};

  // Control de pantalla y lista visible
  static String? pantallaActual; // 'inicio', 'lista_cantos', o null
  static int? idListaAbierta;
  static int? idListaProxima;
  static BuildContext? contextoListaAbierta;
  static Future<void> Function()? onSincronizarListaAbierta;
  static Future<void> Function()? onSincronizarInicio;
  static BuildContext Function()? _obtenerContextoInicio;

  static Future<void> notificarCambioLista({
    required int idlistas,
    required String nombreLista,
    required String tipoCambio,
  }) async {
    try {
      final int ahora = DateTime.now().millisecondsSinceEpoch;
      _ultimoTimestampProcesado = ahora;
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
    } catch (_) {}
  }

  /// Limpia avisos pendientes (llamar cuando el usuario sincronice manualmente o acepte)
  static void limpiarPendiente({int? idlistas}) {
    if (idlistas != null) {
      _avisosPendientesPorLista.remove(idlistas);
    } else {
      _avisosPendientesPorLista.clear();
    }
  }

  static void iniciarEscucha({
    required BuildContext Function() obtenerContexto,
    required Future<void> Function() onSincronizarSolicitado,
  }) {
    _obtenerContextoInicio = obtenerContexto;
    onSincronizarInicio = onSincronizarSolicitado;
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
          if (ts <= _ultimoTimestampProcesado) return;
          _ultimoTimestampProcesado = ts;

          final int idListaModificada = (data['idlistas'] ?? 0) as int;
          if (idListaModificada > 0) {
            _avisosPendientesPorLista[idListaModificada] = data;
          }

          await verificarAlertaPendiente();
        });
  }

  /// Muestra un SnackBar sutil flotante si la lista visible tiene cambios pendientes
  static Future<void> verificarAlertaPendiente() async {
    if (_bannerVisible) return;

    int? idObjetivo;
    if (pantallaActual == 'lista_cantos' && idListaAbierta != null) {
      idObjetivo = idListaAbierta;
    } else if (pantallaActual == 'inicio' && idListaProxima != null) {
      idObjetivo = idListaProxima;
    }

    if (idObjetivo == null ||
        !_avisosPendientesPorLista.containsKey(idObjetivo)) {
      return;
    }

    final data = _avisosPendientesPorLista[idObjetivo]!;
    final BuildContext? ctx =
        (pantallaActual == 'lista_cantos' &&
            contextoListaAbierta != null &&
            contextoListaAbierta!.mounted)
        ? contextoListaAbierta
        : _obtenerContextoInicio?.call();

    if (ctx == null || !ctx.mounted) return;

    final String nombreLista = (data['nombreLista'] ?? 'esta lista').toString();
    final String autorCambio = (data['usuario'] ?? 'Alguien').toString();
    final messenger = ScaffoldMessenger.of(ctx);

    _bannerVisible = true;
    messenger.hideCurrentSnackBar();

    final controller = messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: const Color(0xFF232733),
        duration: const Duration(seconds: 8),
        content: Row(
          children: [
            const Icon(Icons.sync_rounded, color: Colors.amber, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '$autorCambio actualizó "$nombreLista"',
                style: const TextStyle(color: Colors.white, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Sincronizar',
          textColor: Colors.amber,
          onPressed: () async {
            limpiarPendiente(idlistas: idObjetivo);
            if (pantallaActual == 'lista_cantos' &&
                onSincronizarListaAbierta != null) {
              await onSincronizarListaAbierta!();
            } else if (onSincronizarInicio != null) {
              await onSincronizarInicio!();
            }
          },
        ),
      ),
    );

    await controller.closed;
    _bannerVisible = false;
  }

  static void detenerEscucha() {
    _suscripcion?.cancel();
  }
}
