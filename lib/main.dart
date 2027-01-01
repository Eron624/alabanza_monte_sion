import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/services/update_service.dart';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:alabanza_monte_sion/lista_proxima.dart';
import 'package:alabanza_monte_sion/tarjetas_dashboard.dart';
import 'package:alabanza_monte_sion/pantalla_login.dart';
import 'package:alabanza_monte_sion/pantalla_cuenta.dart';
import 'package:alabanza_monte_sion/pantalla_configuracion.dart';
import 'package:alabanza_monte_sion/pantalla_todos_cantos.dart';
import 'package:alabanza_monte_sion/pantalla_todas_listas.dart';
import 'package:alabanza_monte_sion/pantalla_crear_lista.dart';
import 'package:alabanza_monte_sion/pantalla_busqueda.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await SesionUsuario.inicializar();
  await ConfiguracionApp.inicializar();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ConfiguracionApp.temaNotifier,
      builder: (context, modoTemaActual, _) {
        return ValueListenableBuilder<double>(
          valueListenable: ConfiguracionApp.escalaInterfazNotifier,
          builder: (context, escalaInterfaz, _) {
            return ValueListenableBuilder<Color>(
              valueListenable: ConfiguracionApp.colorAcentoNotifier,
              builder: (context, colorAcento, _) {
                return MaterialApp(
                  title: 'Alabanza Monte Sión',
                  debugShowCheckedModeBanner: false,
                  themeMode: modoTemaActual,
                  // Aplica la escala global a todos los textos de la interfaz
                  builder: (context, child) {
                    return MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(escalaInterfaz)),
                      child: child!,
                    );
                  },
                  theme: ThemeData(
                    brightness: Brightness.light,
                    scaffoldBackgroundColor: Colors.white,
                    cardColor: Colors.white,
                    colorScheme: ColorScheme.fromSeed(
                      seedColor: colorAcento,
                      brightness: Brightness.light,
                    ),
                  ),
                  darkTheme: ThemeData(
                    brightness: Brightness.dark,
                    scaffoldBackgroundColor: const Color(0xFF121212),
                    cardColor: const Color(0xFF1E1E1E),
                    colorScheme: ColorScheme.fromSeed(
                      seedColor: colorAcento,
                      brightness: Brightness.dark,
                    ),
                  ),
                  home: const MyHomePage(title: 'Alabanza Monte Sión'),
                );
              },
            );
          },
        );
      },
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  bool _sincronizando = false;
  String? _usuarioLogueado;
  Completer<String>? _completerSincronizacion;

  final GlobalKey<ListaProximaState> _listaProximaKey =
      GlobalKey<ListaProximaState>();

  final WebViewController _webController = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted);

  @override
  void initState() {
    super.initState();
    _cargarSesion();
    SesionUsuario.usuarioNotifier.addListener(_alCambiarSesionGlobal);

    NotificadorCambiosFirebase.pantallaActual = 'inicio';

    NotificadorCambiosFirebase.iniciarEscucha(
      obtenerContexto: () => context,
      onSincronizarSolicitado: () => _sincronizarCantos(silencioso: false),
    );

    _webController.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (String url) async {
          if (_completerSincronizacion == null ||
              _completerSincronizacion!.isCompleted) {
            return;
          }
          try {
            final rawResult = await _webController.runJavaScriptReturningResult(
              'document.body.innerText',
            );
            String texto = rawResult.toString();
            if (texto.startsWith('"') && texto.endsWith('"')) {
              texto = jsonDecode(texto);
            }
            if (texto.contains('"success"') &&
                !_completerSincronizacion!.isCompleted) {
              _completerSincronizacion!.complete(texto);
            }
          } catch (_) {}
        },
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sincronizarCantos(silencioso: true);
      UpdateService.checkForUpdate(context);
    });
  }

  void _alCambiarSesionGlobal() {
    _cargarSesion();
    // Si estás en main.dart, también recarga la tarjeta ListaProxima:
    _listaProximaKey.currentState?.recargarDesdeLocal();
  }

  @override
  void dispose() {
    SesionUsuario.usuarioNotifier.removeListener(_alCambiarSesionGlobal);
    NotificadorCambiosFirebase.detenerEscucha();
    super.dispose();
  }

  Future<void> _cargarSesion() async {
    final user = await SesionUsuario.obtenerUsuarioActual();
    if (mounted) {
      setState(() => _usuarioLogueado = user);
    }
  }

  Future<String> _descargarUrlConWebView(String url) async {
    try {
      await _webController.runJavaScript('document.body.innerText = "";');
    } catch (_) {}

    _completerSincronizacion = Completer<String>();
    await _webController.loadRequest(Uri.parse(url));
    return _completerSincronizacion!.future.timeout(
      const Duration(seconds: 20),
    );
  }

  Future<void> _sincronizarCantos({bool silencioso = false}) async {
    if (_sincronizando) return;
    setState(() => _sincronizando = true);

    if (!await SincronizadorApp.hayConexionInternet()) {
      await _listaProximaKey.currentState?.recargarDesdeLocal();
      if (mounted) {
        setState(() => _sincronizando = false);
        if (!silencioso) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sin conexión: vista local actualizada'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
      return;
    }

    try {
      final jsonCantos = await _descargarUrlConWebView(
        'https://alabanzamontesion.gt.tc/alabanza/includes/php/api_cantos.php',
      );

      final totalCantos = await BaseDatosLocal.instancia.guardarCantosDesdeApi(
        jsonCantos,
      );

      final jsonEtiquetas = await _descargarUrlConWebView(
        'https://alabanzamontesion.gt.tc/alabanza/includes/php/api_etiquetas.php',
      );

      await BaseDatosLocal.instancia.guardarEtiquetasDesdeApi(jsonEtiquetas);

      final jsonListas = await _descargarUrlConWebView(
        'https://alabanzamontesion.gt.tc/alabanza/includes/php/api_listas.php',
      );

      final totalListas = await BaseDatosLocal.instancia.guardarListasDesdeApi(
        jsonListas,
      );

      final jsonServicios = await _descargarUrlConWebView(
        'https://alabanzamontesion.gt.tc/alabanza/includes/php/api_servicios.php',
      );

      await BaseDatosLocal.instancia.guardarServiciosDesdeApi(jsonServicios);

      if (mounted) {
        await SincronizadorApp.verificarYSubirListasLocales(
          context,
          (uri) => _descargarUrlConWebView(uri.toString()),
        );
      }

      NotificadorCambiosFirebase.limpiarPendiente();
      await _listaProximaKey.currentState?.recargarDesdeLocal();

      if (!mounted) return;
      if (!silencioso) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Sincronizado: $totalCantos cantos y $totalListas listas',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      if (!silencioso) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _sincronizando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorIconoDrawer = esOscuro ? Colors.white : Colors.black87;

    return ValueListenableBuilder<Color>(
      valueListenable: ConfiguracionApp.colorAcentoNotifier,
      builder: (context, colorPrimario, _) {
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            toolbarHeight: 80.0,
            backgroundColor: colorPrimario,
            title: Text(
              widget.title,
              maxLines: 3,
              softWrap: true,
              textAlign: TextAlign.start,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30.0,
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
                      size: 40.0,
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
                              _usuarioLogueado ?? 'Alabanza Monte Sión',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Poppins',
                              ),
                            ),
                          ],
                        ),
                      ),
                      ListTile(
                        leading: Icon(Icons.home, color: colorIconoDrawer),
                        title: const Text('Inicio'),
                        onTap: () {
                          Navigator.pop(context);
                        },
                      ),
                      if (_usuarioLogueado != null)
                        ListTile(
                          leading: Icon(Icons.person, color: colorIconoDrawer),
                          title: const Text('Cuenta'),
                          onTap: () async {
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            NotificadorCambiosFirebase.pantallaActual = null;
                            await navigator.push(
                              MaterialPageRoute(
                                builder: (_) => const PantallaCuenta(),
                              ),
                            );
                            NotificadorCambiosFirebase.pantallaActual = 'inicio';
                            NotificadorCambiosFirebase.verificarAlertaPendiente();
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
                                _sincronizarCantos(silencioso: false);
                              },
                      ),
                      ListTile(
                        leading: Icon(Icons.settings, color: colorIconoDrawer),
                        title: const Text('Configuración'),
                        onTap: () async {
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          NotificadorCambiosFirebase.pantallaActual = null;
                          await navigator.push(
                            MaterialPageRoute(
                              builder: (_) => const PantallaConfiguracion(),
                            ),
                          );
                          if (mounted) {
                            setState(() {});
                          }
                          NotificadorCambiosFirebase.pantallaActual = 'inicio';
                          NotificadorCambiosFirebase.verificarAlertaPendiente();
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SafeArea(
                  top: false,
                  child: _usuarioLogueado != null
                      ? ListTile(
                          leading: const Icon(Icons.logout, color: Colors.red),
                          title: const Text(
                            'Cerrar Sesión',
                            style: TextStyle(color: Colors.red),
                          ),
                          onTap: () async {
                            final navigator = Navigator.of(context);
                            navigator.pop(); // Cierra el Drawer
                            await SesionUsuario.confirmarYCerrarSesion(
                              navigator.context,
                            );
                          },
                        )
                      : ListTile(
                          leading: Icon(
                            Icons.login,
                            color: colorPrimario,
                          ),
                          title: Text(
                            'Iniciar Sesión',
                            style: TextStyle(
                              color: colorPrimario,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          onTap: () async {
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            NotificadorCambiosFirebase.pantallaActual = null;
                            final inicioExitoso = await navigator.push(
                              MaterialPageRoute(
                                builder: (context) => const PantallaLogin(),
                              ),
                            );
                            NotificadorCambiosFirebase.pantallaActual = 'inicio';
                            if (inicioExitoso == true) {
                              await _cargarSesion();
                              await _listaProximaKey.currentState
                                  ?.recargarDesdeLocal();
                            }
                            NotificadorCambiosFirebase.verificarAlertaPendiente();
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
              RefreshIndicator(
                color: colorPrimario,
                onRefresh: () => _sincronizarCantos(silencioso: false),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 6.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListaProxima(key: _listaProximaKey),
                    const SizedBox(height: 12.0),
                    const Divider(),
                    const SizedBox(height: 6.0),
                      TarjetasDashboard(
                        onAbrirBusqueda: () async {
                          NotificadorCambiosFirebase.pantallaActual = null;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PantallaBusqueda(),
                            ),
                          );
                          NotificadorCambiosFirebase.pantallaActual = 'inicio';
                          NotificadorCambiosFirebase.verificarAlertaPendiente();
                        },
                        onAbrirCrearLista: () async {
                          NotificadorCambiosFirebase.pantallaActual = null;
                          final creada = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PantallaCrearLista(),
                            ),
                          );
                          NotificadorCambiosFirebase.pantallaActual = 'inicio';
                          if (creada == true) {
                            await _listaProximaKey.currentState
                                ?.recargarDesdeLocal();
                          }
                          NotificadorCambiosFirebase.verificarAlertaPendiente();
                        },
                        onAbrirCantos: () async {
                          NotificadorCambiosFirebase.pantallaActual = null;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PantallaTodosCantos(),
                            ),
                          );
                          NotificadorCambiosFirebase.pantallaActual = 'inicio';
                          NotificadorCambiosFirebase.verificarAlertaPendiente();
                        },
                        onAbrirTodasListas: () async {
                          NotificadorCambiosFirebase.pantallaActual = null;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PantallaTodasListas(),
                            ),
                          );
                          NotificadorCambiosFirebase.pantallaActual = 'inicio';
                          await _listaProximaKey.currentState?.recargarDesdeLocal();
                          NotificadorCambiosFirebase.verificarAlertaPendiente();
                        },
                      ),
                  ],
                ),
              ),
              ),
            ],
          ),
        );
      }
    );
  }
}
