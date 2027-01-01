import 'dart:async';
import 'dart:convert';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/pantalla_configuracion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PantallaCuenta extends StatefulWidget {
  const PantallaCuenta({super.key});

  @override
  State<PantallaCuenta> createState() => _PantallaCuentaState();
}

class _PantallaCuentaState extends State<PantallaCuenta> {
  Map<String, dynamic>? _datosUsuario;
  bool _cargando = true;
  bool _sincronizando = false;
  double _tamanoLetra = 14.0;

  Completer<String>? _completerWeb;
  final WebViewController _webController = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted);

  @override
  void initState() {
    super.initState();
    _cargarDatos();
    SesionUsuario.usuarioNotifier.addListener(_alCambiarSesionGlobal);

    _webController.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (String url) async {
          if (_completerWeb == null || _completerWeb!.isCompleted) return;
          try {
            final rawResult = await _webController
                .runJavaScriptReturningResult('document.body.innerText');
            String texto = rawResult.toString();
            if (texto.startsWith('"') && texto.endsWith('"')) {
              texto = jsonDecode(texto);
            }
            if ((texto.contains('"success"') || texto.contains('Error')) &&
                !_completerWeb!.isCompleted) {
              _completerWeb!.complete(texto);
            }
          } catch (_) {}
        },
      ),
    );
  }

  void _alCambiarSesionGlobal() {
    if (SesionUsuario.usuarioNotifier.value == null && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      _cargarDatos();
    }
  }

  @override
  void dispose() {
    SesionUsuario.usuarioNotifier.removeListener(_alCambiarSesionGlobal);
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    final datos = await SesionUsuario.obtenerDatosCompletos();
    if (mounted) {
      setState(() {
        _datosUsuario = datos;
        _cargando = false;
      });
    }
  }

  void _cambiarTamanoLetra(double delta) {
    setState(() {
      _tamanoLetra = (_tamanoLetra + delta).clamp(11.0, 22.0);
    });
  }

  Future<String> _ejecutarPeticionWebView(Uri uri) async {
    try {
      await _webController.runJavaScript('document.body.innerText = "";');
    } catch (_) {}

    _completerWeb = Completer<String>();
    await _webController.loadRequest(uri);
    return _completerWeb!.future.timeout(const Duration(seconds: 20));
  }

  Future<void> _sincronizarTodo() async {
    if (_sincronizando) return;
    setState(() => _sincronizando = true);

    try {
      final jsonCantos = await _ejecutarPeticionWebView(
        Uri.parse('https://gt.tc'),
      );
      final totalCantos = await BaseDatosLocal.instancia.guardarCantosDesdeApi(jsonCantos);

      final jsonEtiquetas = await _ejecutarPeticionWebView(
        Uri.parse('https://gt.tc'),
      );
      await BaseDatosLocal.instancia.guardarEtiquetasDesdeApi(jsonEtiquetas);

      final jsonListas = await _ejecutarPeticionWebView(
        Uri.parse('https://gt.tc'),
      );
      final totalListas = await BaseDatosLocal.instancia.guardarListasDesdeApi(jsonListas);

      final jsonServicios = await _ejecutarPeticionWebView(
        Uri.parse('https://gt.tc'),
      );
      await BaseDatosLocal.instancia.guardarServiciosDesdeApi(jsonServicios);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sincronizado: $totalCantos cantos y $totalListas listas'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  String _obtenerNombreRol(int tipoUsr) {
    switch (tipoUsr) {
      case 1:
        return 'Administrador';
      case 0:
        return 'Integrante (Editor)';
      case 2:
      default:
        return 'Observador (Solo lectura)';
    }
  }

  Widget _filaDato({
    required IconData icono,
    required String etiqueta,
    required String valor,
    required Color colorTextoPrincipal,
    required Color colorTextoSecundario,
    required Color colorPrimario,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8.0),
            decoration: BoxDecoration(
              color: colorPrimario.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: Icon(icono, color: colorPrimario, size: 22),
          ),
          const SizedBox(width: 14.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: _tamanoLetra - 2.0,
                    color: colorTextoSecundario,
                  ),
                ),
                Text(
                  valor.isEmpty ? 'No registrado' : valor,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: _tamanoLetra,
                    fontWeight: FontWeight.w600,
                    color: colorTextoPrincipal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorIconoDrawer = esOscuro ? Colors.white : Colors.black87;
    final Color colorFondoPantalla = esOscuro ? const Color(0xFF121212) : const Color(0xFFF4F6F9);
    final Color colorTarjeta = esOscuro ? const Color(0xFF1E1E1E) : Colors.white;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario = esOscuro ? Colors.white70 : Colors.black54;
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;

    final String usuario = _datosUsuario?['usuario'] ?? '';
    final String nombreCompleto = [
      _datosUsuario?['primer_nombre'] ?? '',
      _datosUsuario?['segundo_nombre'] ?? '',
      _datosUsuario?['apell_pat'] ?? '',
      _datosUsuario?['apell_mat'] ?? '',
    ].where((s) => s.toString().trim().isNotEmpty).join(' ');

    final String celular = _datosUsuario?['celular'] ?? '';
    final int tipoUsr = _datosUsuario?['tipo_usr'] ?? 2;

    return Scaffold(
      backgroundColor: colorFondoPantalla,
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Mi Cuenta',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        actions: [
          Builder(
            builder: (context) => Container(
              margin: const EdgeInsets.only(right: 12.0),
              child: IconButton(
                padding: const EdgeInsets.all(8.0),
                icon: const Icon(
                  Icons.menu_rounded,
                  color: Colors.white,
                  size: 36.0,
                ),
                tooltip: 'Menú',
                onPressed: () {
                  Scaffold.of(context).openEndDrawer();
                },
              ),
            ),
          ),
        ],
      ),
      endDrawer: Drawer(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  DrawerHeader(
                    decoration: const BoxDecoration(color: Colors.black),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Image.asset(
                          "assets/images/img_logo_sfr.png",
                          height: 70,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          usuario.isNotEmpty ? usuario : 'Alabanza Monte Sión',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Poppins',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 8.0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tamaño de letra (${_tamanoLetra.toStringAsFixed(1)})',
                          style: TextStyle(
                            fontFamily: 'Poppins',
fontSize: 13.0,
                            fontWeight: FontWeight.w600,
                            color: colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 8.0),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _tamanoLetra <= 11.0
                                    ? null
                                    : () => _cambiarTamanoLetra(-1.5),
                                icon: Icon(
                                  Icons.text_decrease_rounded,
                                  color: colorIconoDrawer,
                                ),
                                label: Text(
                                  'A-',
                                  style: TextStyle(
                                    color: colorTextoPrincipal,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10.0),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _tamanoLetra >= 22.0
                                    ? null
                                    : () => _cambiarTamanoLetra(1.5),
                                icon: Icon(
                                  Icons.text_increase_rounded,
                                  color: colorIconoDrawer,
                                ),
                                label: Text(
                                  'A+',
                                  style: TextStyle(
                                    color: colorTextoPrincipal,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  ListTile(
                    leading: Icon(Icons.home, color: colorIconoDrawer),
                    title: const Text('Inicio'),
                    onTap: () {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    },
                  ),
                  ListTile(
                    leading: Icon(Icons.person, color: colorIconoDrawer),
                    title: const Text('Cuenta'),
                    selected: true,
                    onTap: () {
                      Navigator.pop(context); // Ya estamos en Cuenta
                    },
                  ),
                  ListTile(
                    leading: _sincronizando
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Icon(Icons.sync, color: colorIconoDrawer),
                    title: Text(
                      _sincronizando ? 'Sincronizando...' : 'Sincronizar',
                    ),
                    onTap: _sincronizando
                        ? null
                        : () {
                            Navigator.pop(context);
                            _sincronizarTodo();
                          },
                  ),
                  ListTile(
                    leading: Icon(Icons.settings, color: colorIconoDrawer),
                    title: const Text('Configuración'),
                    onTap: () {
                      Navigator.pop(context); // Cierra el Drawer
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PantallaConfiguracion(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text(
                  'Cerrar Sesión',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  navigator.pop(); // Cierra el Drawer
                  final cerro = await SesionUsuario.confirmarYCerrarSesion(
                    navigator.context,
                  );
                  if (cerro) {
                    navigator.popUntil((route) => route.isFirst);
                  }
                },
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          SizedBox(
            width: 1,
            height: 1,
            child: Opacity(
              opacity: 0.01,
              child: WebViewWidget(controller: _webController),
            ),
          ),
          _cargando
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Encabezado con Avatar e iniciales
                      Container(
                        padding: const EdgeInsets.all(20.0),
                        decoration: BoxDecoration(
                          color: colorTarjeta,
                          borderRadius: BorderRadius.circular(12.0),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 38,
                              backgroundColor: colorPrimario,
                              child: Text(
                                usuario.isNotEmpty
                                    ? usuario[0].toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontFamily: 'Poppins',
                                ),
                              ),
                            ),
                            const SizedBox(height: 12.0),
                            Text(
                              nombreCompleto.isNotEmpty
                                  ? nombreCompleto
                                  : usuario,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: _tamanoLetra + 4.0,
                                fontWeight: FontWeight.bold,
                                color: colorTextoPrincipal,
                              ),
                            ),
                            const SizedBox(height: 4.0),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                                vertical: 4.0,
                              ),
                              decoration: BoxDecoration(
                                color: colorPrimario.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20.0),
                              ),
                              child: Text(
                                _obtenerNombreRol(tipoUsr),
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: colorPrimario,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16.0),
                      // Tarjeta de detalles de cuenta
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 8.0,
                        ),
                        decoration: BoxDecoration(
                          color: colorTarjeta,
                          borderRadius: BorderRadius.circular(12.0),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            _filaDato(
                              icono: Icons.alternate_email_rounded,
                              etiqueta: 'Usuario',
                              valor: usuario,
                              colorTextoPrincipal: colorTextoPrincipal,
                              colorTextoSecundario: colorTextoSecundario,
                              colorPrimario: colorPrimario,
                            ),
                            Divider(
                              height: 1,
                              color: esOscuro ? Colors.white12 : Colors.black12,
                            ),
                            _filaDato(
                              icono: Icons.badge_outlined,
                              etiqueta: 'Nombre completo',
                              valor: nombreCompleto,
                              colorTextoPrincipal: colorTextoPrincipal,
                              colorTextoSecundario: colorTextoSecundario,
                              colorPrimario: colorPrimario,
                            ),
                            Divider(
                              height: 1,
                              color: esOscuro ? Colors.white12 : Colors.black12,
                            ),
                            _filaDato(
                              icono: Icons.phone_android_rounded,
                              etiqueta: 'Teléfono celular',
                              valor: celular,
                              colorTextoPrincipal: colorTextoPrincipal,
                              colorTextoSecundario: colorTextoSecundario,
                              colorPrimario: colorPrimario,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ],
      ),
    );
  }
}
