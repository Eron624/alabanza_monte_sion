import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SesionUsuario {
  static const String _keyUsuario = 'usuario_login';
  static const String _keyPrimerNombre = 'usuario_primer_nombre';
  static const String _keySegundoNombre = 'usuario_segundo_nombre';
  static const String _keyApellPat = 'usuario_apell_pat';
  static const String _keyApellMat = 'usuario_apell_mat';
  static const String _keyCelular = 'usuario_celular';
  static const String _keyTipo = 'usuario_tipo_usr';

  static final ValueNotifier<String?> usuarioNotifier = ValueNotifier<String?>(
    null,
  );

  static Future<void> inicializar() async {
    final prefs = await SharedPreferences.getInstance();
    usuarioNotifier.value = prefs.getString(_keyUsuario);
  }

    static Future<bool> confirmarYCerrarSesion(BuildContext context) async {
    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Cerrar Sesión',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          content: const Text(
            '¿Estás seguro de que deseas cerrar sesión?',
            style: TextStyle(fontFamily: 'Poppins', fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Cerrar Sesión'),
            ),
          ],
        );
      },
    );

    if (confirmar == true) {
      await cerrarSesion();
      return true;
    }
    return false;
  }

  static Future<void> guardarSesion({
    required String usuario,
    required String primerNombre,
    String segundoNombre = '',
    required String apellPat,
    String apellMat = '',
    String celular = '',
    required int tipoUsr,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUsuario, usuario);
    await prefs.setString(_keyPrimerNombre, primerNombre);
    await prefs.setString(_keySegundoNombre, segundoNombre);
    await prefs.setString(_keyApellPat, apellPat);
    await prefs.setString(_keyApellMat, apellMat);
    await prefs.setString(_keyCelular, celular);
    await prefs.setInt(_keyTipo, tipoUsr);

    usuarioNotifier.value = usuario;
  }

  static Future<Map<String, dynamic>?> obtenerDatosCompletos() async {
    final prefs = await SharedPreferences.getInstance();
    final usuario = prefs.getString(_keyUsuario);
    if (usuario == null || usuario.isEmpty) return null;

    return {
      'usuario': usuario,
      'primer_nombre': prefs.getString(_keyPrimerNombre) ?? '',
      'segundo_nombre': prefs.getString(_keySegundoNombre) ?? '',
      'apell_pat': prefs.getString(_keyApellPat) ?? '',
      'apell_mat': prefs.getString(_keyApellMat) ?? '',
      'celular': prefs.getString(_keyCelular) ?? '',
      'tipo_usr': prefs.getInt(_keyTipo) ?? 2,
    };
  }

  static Future<String?> obtenerUsuarioActual() async {
    final prefs = await SharedPreferences.getInstance();
    final user = prefs.getString(_keyUsuario);
    usuarioNotifier.value = user;
    return user;
  }

  static Future<bool> puedeEditar() async {
    final prefs = await SharedPreferences.getInstance();
    final usuario = prefs.getString(_keyUsuario);
    if (usuario == null || usuario.isEmpty) return false;
    final tipo = prefs.getInt(_keyTipo) ?? 2;
    return tipo == 0 || tipo == 1;
  }

  static Future<void> cerrarSesion() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUsuario);
    await prefs.remove(_keyPrimerNombre);
    await prefs.remove(_keySegundoNombre);
    await prefs.remove(_keyApellPat);
    await prefs.remove(_keyApellMat);
    await prefs.remove(_keyCelular);
    await prefs.remove(_keyTipo);

    usuarioNotifier.value = null;
  }
}
