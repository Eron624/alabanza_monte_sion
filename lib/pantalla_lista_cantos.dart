import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/modelos_extra.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todas_listas.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart'; 
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:alabanza_monte_sion/pantalla_configuracion.dart';
import 'package:alabanza_monte_sion/pantalla_cuenta.dart';
import 'package:alabanza_monte_sion/pantalla_login.dart';
import 'package:alabanza_monte_sion/pantalla_crear_lista.dart';
import 'package:alabanza_monte_sion/pantalla_ver_canto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PantallaListaCantos extends StatefulWidget {
  final ListaAlabanza lista;
  final List<CantoServicio> cantos;

  const PantallaListaCantos({
    super.key,
    required this.lista,
    required this.cantos,
  });

  @override
  State<PantallaListaCantos> createState() => _PantallaListaCantosState();
}

class _PantallaListaCantosState extends State<PantallaListaCantos> {
  double _tamanoLetra = 13.5;
  bool _guardando = false;
  bool _sincronizando = false;
  bool _modoCarrusel = false;
  bool _soloLetra = false;
  final PageController _pageController = PageController();
  int _paginaActualCarrusel = 0;
  final ScrollController _scrollVerticalController = ScrollController();
  bool _mostrarBotonArriba = false;
  String? _usuarioLogueado;
  bool _puedeEditar = false;

  late List<CantoServicio> _cantosActuales;
  late List<GlobalKey> _llavesCantos;
  late List<int> _semitonosExtra;
  late List<bool> _collapseAbierto;
  late List<String> _tonosGuardados;

    Completer<String>? _completerWeb;
  WebViewController? _webController;

  WebViewController _obtenerWebController() {
    if (_webController != null) return _webController!;

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) async {
            if (_completerWeb == null || _completerWeb!.isCompleted) {
              return;
            }
            try {
              final rawResult = await _webController!
                  .runJavaScriptReturningResult('document.body.innerText');
              String texto = rawResult.toString();
              if (texto.startsWith('"') && texto.endsWith('"')) {
                texto = jsonDecode(texto);
              }
              if ((texto.contains('"success"') ||
                      texto.contains('Error') ||
                      texto.contains('Warning')) &&
                  !_completerWeb!.isCompleted) {
                _completerWeb!.complete(texto);
              }
            } catch (_) {}
          },
        ),
      );
    _webController = controller;
    return controller;
  }

  @override
  void initState() {
    super.initState();
    _tamanoLetra = ConfiguracionApp.tamanoLetraCantoNotifier.value;
    _soloLetra = ConfiguracionApp.soloLetraNotifier.value;
    ConfiguracionApp.soloLetraNotifier.addListener(_sincronizarSoloLetraGlobal);
    if (ConfiguracionApp.pantallaActivaNotifier.value) {
      WakelockPlus.enable();
    }
    _cargarSesion();
    SesionUsuario.usuarioNotifier.addListener(_alCambiarSesionGlobal);
    _inicializarDatos(widget.cantos);
    _scrollVerticalController.addListener(_alHacerScrollVertical);
    ConfiguracionApp.notacionLatinaNotifier.addListener(_actualizarVistaConfig);
    ConfiguracionApp.tamanoLetraCantoNotifier.addListener(
      _sincronizarTamanoGlobal,
    );

    NotificadorCambiosFirebase.pantallaActual = 'lista_cantos';
    NotificadorCambiosFirebase.idListaAbierta = widget.lista.idlistas;
    NotificadorCambiosFirebase.contextoListaAbierta = context;
    NotificadorCambiosFirebase.onSincronizarListaAbierta =
        _sincronizarListaActual;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificadorCambiosFirebase.verificarAlertaPendiente();
    });
  }

  void _alCambiarSesionGlobal() {
    _cargarSesion();
  }

  void _actualizarVistaConfig() {
    if (mounted) setState(() {});
  }

  void _sincronizarTamanoGlobal() {
    if (mounted) {
      setState(() {
        _tamanoLetra = ConfiguracionApp.tamanoLetraCantoNotifier.value;
      });
    }
  }

  void _sincronizarSoloLetraGlobal() {
    if (mounted) {
      setState(() {
        _soloLetra = ConfiguracionApp.soloLetraNotifier.value;
      });
    }
  }

  void _alHacerScrollVertical() {
  final mostrar =
      _scrollVerticalController.hasClients &&
      _scrollVerticalController.offset > 350;
  if (mostrar != _mostrarBotonArriba && mounted) {
    setState(() => _mostrarBotonArriba = mostrar);
  }
}

void _subirArriba() {
  if (_scrollVerticalController.hasClients) {
    _scrollVerticalController.animateTo(
      0,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  }
}

  @override
  void dispose() {
    SesionUsuario.usuarioNotifier.removeListener(_alCambiarSesionGlobal);
    ConfiguracionApp.notacionLatinaNotifier.removeListener(
      _actualizarVistaConfig,
    );
    ConfiguracionApp.tamanoLetraCantoNotifier.removeListener(
      _sincronizarTamanoGlobal,
    );

    ConfiguracionApp.soloLetraNotifier.removeListener(
      _sincronizarSoloLetraGlobal,
    );
    WakelockPlus.disable();

    NotificadorCambiosFirebase.onSincronizarListaAbierta = null;
    NotificadorCambiosFirebase.contextoListaAbierta = null;
    NotificadorCambiosFirebase.idListaAbierta = null;
    NotificadorCambiosFirebase.pantallaActual = 'inicio';

    _scrollVerticalController.removeListener(_alHacerScrollVertical);
    _scrollVerticalController.dispose();

    _pageController.dispose();

    super.dispose();
  }

  Future<void> _cargarSesion() async {
    final user = await SesionUsuario.obtenerUsuarioActual();
    final permiso = await SesionUsuario.puedeEditar();
    if (mounted) {
      setState(() {
        _usuarioLogueado = user;
        _puedeEditar = permiso;
      });
    }
  }

  void _inicializarDatos(List<CantoServicio> nuevaLista) {
    _cantosActuales = nuevaLista;
    _llavesCantos = List.generate(_cantosActuales.length, (_) => GlobalKey());
    _semitonosExtra = List.filled(_cantosActuales.length, 0);
    _collapseAbierto = List.filled(_cantosActuales.length, false);
    _tonosGuardados = _cantosActuales.map((c) => c.tonoTocar).toList();
  }

    Future<String> _ejecutarPeticionWebView(Uri uri) async {
    final ctrl = _obtenerWebController();
    try {
      await ctrl.runJavaScript('document.body.innerText = "";');
    } catch (_) {}

    _completerWeb = Completer<String>();
    await ctrl.loadRequest(uri);
    return _completerWeb!.future.timeout(const Duration(seconds: 20));
  }

  Future<void> _sincronizarListaActual() async {
    if (_sincronizando || _guardando) return;
    setState(() => _sincronizando = true);

    try {
      if (!await SincronizadorApp.hayConexionInternet()) {
        final cantosLocales = await BaseDatosLocal.instancia
            .consultarCantosDeLista(widget.lista.idlistas);
        if (!mounted) return;
        setState(() => _inicializarDatos(cantosLocales));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sin conexión: datos locales recargados'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      final jsonCantos = await _ejecutarPeticionWebView(
        Uri.parse('https://alabanzamontesion.gt.tc/alabanza/includes/php/api_cantos.php'),
      );
      await BaseDatosLocal.instancia.guardarCantosDesdeApi(jsonCantos);

      final jsonEtiquetas = await _ejecutarPeticionWebView(
        Uri.parse('https://alabanzamontesion.gt.tc/alabanza/includes/php/api_etiquetas.php'),
      );
      await BaseDatosLocal.instancia.guardarEtiquetasDesdeApi(jsonEtiquetas);

      final jsonListas = await _ejecutarPeticionWebView(
        Uri.parse('https://alabanzamontesion.gt.tc/alabanza/includes/php/api_listas.php'),
      );
      await BaseDatosLocal.instancia.guardarListasDesdeApi(jsonListas);

      final jsonServicios = await _ejecutarPeticionWebView(
        Uri.parse('https://alabanzamontesion.gt.tc/alabanza/includes/php/api_servicios.php'),
      );
      await BaseDatosLocal.instancia.guardarServiciosDesdeApi(jsonServicios);

      NotificadorCambiosFirebase.limpiarPendiente(
        idlistas: widget.lista.idlistas,
      );

      final cantosActualizados = await BaseDatosLocal.instancia
          .consultarCantosDeLista(widget.lista.idlistas);

      if (!mounted) return;
      setState(() {
        _inicializarDatos(cantosActualizados);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lista actualizada correctamente'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al sincronizar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sincronizando = false);
      }
    }
  }

  String _obtenerTonoActual(int index) {
    final item = _cantosActuales[index];
    final tonoBaseGuardado = _tonosGuardados[index];
    final int semitonosBase = TransportadorTonos.calcularSemitonos(
      item.tonoOriginal,
      tonoBaseGuardado,
    );
    final int semitonosTotales = (semitonosBase + _semitonosExtra[index]) % 12;

    return TransportadorTonos.transportarAcorde(
      item.tonoOriginal,
      semitonosTotales,
      usarBemoles: tonoBaseGuardado.contains('b') || tonoBaseGuardado == 'F',
    );
  }

  bool get _hayCambiosSinGuardar {
    for (int i = 0; i < _cantosActuales.length; i++) {
      if (_obtenerTonoActual(i) != _tonosGuardados[i]) {
        return true;
      }
    }
    return false;
  }

  Future<void> _enviarActualizacionInfinityFree(
    int idlistas,
    int idcantos,
    String nuevoTono,
  ) async {
    final uri = Uri.https(
      'alabanzamontesion.gt.tc',
      '/alabanza/includes/php/actualizar_tono_servicio.php',
      {
        'idlistas': idlistas.toString(),
        'idcantos': idcantos.toString(),
        'tonoTocar': nuevoTono,
        'i': '1',
      },
    );

    final respStr = await _ejecutarPeticionWebView(uri);
    final respJson = json.decode(respStr);
    if (respJson['success'] != true) {
      throw Exception(respJson['message'] ?? 'Error en el servidor remoto');
    }
  }
  
  Future<void> _guardarCambiosDeTono() async {
    if (_guardando || _sincronizando || !_puedeEditar) return;
    setState(() => _guardando = true);

    try {
      final bool hayInternet = await SincronizadorApp.hayConexionInternet();
      int actualizados = 0;

      for (int i = 0; i < _cantosActuales.length; i++) {
        final nuevoTono = _obtenerTonoActual(i);
        if (nuevoTono != _tonosGuardados[i]) {
          final idcantos = _cantosActuales[i].canto.idcantos;

          if (widget.lista.idlistas > 0 && hayInternet) {
            await _enviarActualizacionInfinityFree(
              widget.lista.idlistas,
              idcantos,
              nuevoTono,
            );
          }

          await BaseDatosLocal.instancia.actualizarTonoServicioLocal(
            idlistas: widget.lista.idlistas,
            idcantos: idcantos,
            nuevoTono: nuevoTono,
          );

          _tonosGuardados[i] = nuevoTono;
          _semitonosExtra[i] = 0;
          actualizados++;
        }
      }

      if (hayInternet && actualizados > 0) {
        await NotificadorCambiosFirebase.notificarCambioLista(
          idlistas: widget.lista.idlistas,
          nombreLista: widget.lista.nombreLista,
          tipoCambio: 'tono',
        );
      }

      if (!mounted) return;
      final String msg = !hayInternet
          ? 'Sin internet: tonos guardados localmente'
          : (actualizados == 1
                ? 'Tono actualizado en servidor y dispositivo'
                : '$actualizados tonos actualizados en servidor y dispositivo');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: hayInternet ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al guardar cambios: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _guardando = false);
      }
    }
  }

  Future<void> _abrirEdicionLista() async {
    final editada = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PantallaCrearLista(
          listaEditar: widget.lista,
          cantosEditar: _cantosActuales,
        ),
      ),
    );

    if (editada == true && mounted) {
      final cantosActualizados = await BaseDatosLocal.instancia
          .consultarCantosDeLista(widget.lista.idlistas);
      setState(() {
        _inicializarDatos(cantosActualizados);
      });
    }
  }

  void _cambiarTamanoLetra(double delta) {
    final nuevo = (_tamanoLetra + delta).clamp(10.0, 24.0);
    setState(() {
      _tamanoLetra = nuevo;
    });
    ConfiguracionApp.cambiarTamanoLetraCanto(nuevo);
  }

  void _modificarTonoEnVivo(int index, int deltaSemitonos) {
    setState(() {
      _semitonosExtra[index] = (_semitonosExtra[index] + deltaSemitonos) % 12;
    });
  }

  void _irAlCanto(int index) {
    final contextoCanto = _llavesCantos[index].currentContext;
    if (contextoCanto != null) {
      Scrollable.ensureVisible(
        contextoCanto,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
        alignment: 0.02,
      );
    }
  }

  String _formatearFecha(String fechaIso) {
    final fecha = DateTime.tryParse(fechaIso);
    if (fecha == null) return fechaIso;
    const meses = [
      'Enero',
      'Febrero',
      'Marzo',
      'Abril',
      'Mayo',
      'Junio',
      'Julio',
      'Agosto',
      'Septiembre',
      'Octubre',
      'Noviembre',
      'Diciembre',
    ];
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = meses[fecha.month - 1];
    return '$dia de $mes de ${fecha.year}';
  }

    Color? _parsearRgb(String? rgbString) {
    if (rgbString == null) return null;
    final match = RegExp(r'rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)')
        .firstMatch(rgbString);
    if (match != null) {
      return Color.fromARGB(
        255,
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
        int.parse(match.group(3)!),
      );
    }
    return null;
  }

  List<({String char, TextStyle style})> _parsearLineaConEstilos({
    required String lineaHtml,
    required Color colorTextoBase,
    required Color colorAcorde,
    required Color fondoBody,
    required int semitonos,
    required bool usarBemoles,
  }) {
    final List<({String char, TextStyle style})> resultado = [];
    final regex = RegExp(r'(<span[^>]*>.*?<\/span>|<a>.*?<\/a>)');
    int ultimaPos = 0;
    for (final match in regex.allMatches(lineaHtml)) {
      if (match.start > ultimaPos) {
        final texto = lineaHtml.substring(ultimaPos, match.start);
        for (int i = 0; i < texto.length; i++) {
          resultado.add((
            char: texto[i],
            style: TextStyle(color: colorTextoBase),
          ));
        }
      }
      final etiqueta = match.group(0)!;
      if (etiqueta.startsWith('<a>')) {
        final acordeOrig = etiqueta
            .replaceAll('<a>', '')
            .replaceAll('</a>', '');
        final acordeTransp = TransportadorTonos.transportarAcorde(
          acordeOrig,
          semitonos,
          usarBemoles: usarBemoles,
        );
        final acordeMostrar = TransportadorTonos.formatearNotacion(
          acordeTransp,
          usarLatina: ConfiguracionApp.notacionLatinaNotifier.value,
        );
        for (int i = 0; i < acordeMostrar.length; i++) {
          resultado.add((
            char: acordeMostrar[i],
            style: TextStyle(color: colorAcorde, fontWeight: FontWeight.bold),
          ));
        }
      } else if (etiqueta.startsWith('<span')) {
        final bgMatch = RegExp(r'background-color:\s*(rgb\([^)]+\))')
            .firstMatch(etiqueta);
        final colorMatch = RegExp(r'(?<!background-)color:\s*(rgb\([^)]+\))')
            .firstMatch(etiqueta);
        final bgColor = _parsearRgb(bgMatch?.group(1));
        final fgColor = _parsearRgb(colorMatch?.group(1));
        final contenido = etiqueta
            .replaceFirst(RegExp(r'^<span[^>]*>'), '')
            .replaceFirst(RegExp(r'<\/span>$'), '')
            .replaceAll('<a>', ' ')
            .replaceAll('</a>', ' ');
        for (int i = 0; i < contenido.length; i++) {
          resultado.add((
            char: contenido[i],
            style: TextStyle(
              backgroundColor: bgColor,
              color: fgColor ?? colorTextoBase,
              fontWeight: FontWeight.bold,
            ),
          ));
        }
      }
      ultimaPos = match.end;
    }
    if (ultimaPos < lineaHtml.length) {
      final resto = lineaHtml.substring(ultimaPos);
      for (int i = 0; i < resto.length; i++) {
        resultado.add((
          char: resto[i],
          style: TextStyle(color: colorTextoBase),
        ));
      }
    }
    return resultado;
  }

  String _prepararHtmlSegunModo(String htmlRaw) {
    String limpio = htmlRaw
        .replaceAll('<pre>', '')
        .replaceAll('</pre>', '')
        .replaceAll('<div></div>', '\n')
        .replaceAll('<div>', '\n')
        .replaceAll('</div>', '')
        .replaceAll('<br>', '\n')
        .replaceAll('<br/>', '\n')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&');

    if (!_soloLetra) return limpio;

    final lineasOriginales = limpio.split('\n');
    final List<String> lineasFiltradas = [];

        for (final linea in lineasOriginales) {
      final tieneAcordes = linea.contains('<a>');
      final sinAcordesNiTags = linea
          .replaceAll(RegExp(r'<a>.*?<\/a>'), '')
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();

      // Si la línea tenía acordes y al quitarlos solo quedaron espacios, barras, paréntesis, puntos o guiones, se omite por completo
      if (tieneAcordes &&
          sinAcordesNiTags
              .replaceAll(RegExp(r'[\s|/\\().\-–—]+'), '')
              .isEmpty) {
        continue;
      }

      // Si era una línea con letra mezclada (ej. "(<a>G</a>) Alabaré"), limpia también paréntesis o barras que rodeaban al acorde
      final lineaLimpia = linea
          .replaceAll(RegExp(r'\(\s*<a>.*?<\/a>\s*\)'), '')
          .replaceAll(RegExp(r'<a>.*?<\/a>\s*\/\s*<a>.*?<\/a>'), '')
          .replaceAll(RegExp(r'<a>.*?<\/a>'), '');
      lineasFiltradas.add(lineaLimpia);
    }

    return lineasFiltradas.join('\n');
  }

  Widget _construirLetraNativa({
    required String htmlRaw,
    required Color colorTextoBase,
    required Color colorAcorde,
    required Color fondoBody,
    required int semitonos,
    required bool usarBemoles,
  }) {
    String limpio = _prepararHtmlSegunModo(htmlRaw);
    var lineas = limpio.split('\n');
    var widgetsLineas = <Widget>[];
    int i = 0;
    while (i < lineas.length) {
      final String lineaActual = lineas[i];
      final bool tieneAcordes = lineaActual.contains('<a>');
      final String sinEtiquetas = lineaActual
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();
      final bool esLineaSoloAcordes =
          tieneAcordes &&
          (i + 1 < lineas.length) &&
          !lineas[i + 1].contains('<a>') &&
          lineas[i + 1].trim().isNotEmpty &&
          !sinEtiquetas.contains('[');
      if (esLineaSoloAcordes) {
        final charsAcordes = _parsearLineaConEstilos(
          lineaHtml: lineaActual,
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          fondoBody: fondoBody,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        final charsLetra = _parsearLineaConEstilos(
          lineaHtml: lineas[i + 1],
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          fondoBody: fondoBody,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        final int maxLen = charsAcordes.length > charsLetra.length
            ? charsAcordes.length
            : charsLetra.length;
        var bloquesPalabra = <Widget>[];
        int col = 0;
        while (col < maxLen) {
          int inicio = col;
          while (col < maxLen) {
            final cAc = col < charsAcordes.length
                ? charsAcordes[col].char
                : ' ';
            final cLe = col < charsLetra.length ? charsLetra[col].char : ' ';
            if (cAc == ' ' && cLe == ' ' && col > inicio) break;
            col++;
          }
          while (col < maxLen) {
            final cAc = col < charsAcordes.length
                ? charsAcordes[col].char
                : ' ';
            final cLe = col < charsLetra.length ? charsLetra[col].char : ' ';
            if (cAc != ' ' || cLe != ' ') break;
            col++;
          }
          var spansArriba = <TextSpan>[];
          var spansAbajo = <TextSpan>[];
          for (int k = inicio; k < col; k++) {
            if (k < charsAcordes.length) {
              spansArriba.add(
                TextSpan(
                  text: charsAcordes[k].char,
                  style: charsAcordes[k].style,
                ),
              );
            } else {
              spansArriba.add(const TextSpan(text: ' '));
            }
            if (k < charsLetra.length) {
              spansAbajo.add(
                TextSpan(text: charsLetra[k].char, style: charsLetra[k].style),
              );
            } else {
              spansAbajo.add(const TextSpan(text: ' '));
            }
          }
          bloquesPalabra.add(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: _tamanoLetra,
                      height: 1.15,
                    ),
                    children: spansArriba,
                  ),
                ),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: _tamanoLetra,
                      height: 1.25,
                    ),
                    children: spansAbajo,
                  ),
                ),
              ],
            ),
          );
        }
        widgetsLineas.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4.0),
            child: Wrap(children: bloquesPalabra),
          ),
        );
        i += 2;
      } else {
        final charsLinea = _parsearLineaConEstilos(
          lineaHtml: lineaActual,
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          fondoBody: fondoBody,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        widgetsLineas.add(
          Text.rich(
            TextSpan(
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: _tamanoLetra,
                height: 1.4,
                color: colorTextoBase,
              ),
              children: charsLinea
                  .map((c) => TextSpan(text: c.char, style: c.style))
                  .toList(),
            ),
          ),
        );
        i += 1;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgetsLineas,
    );
  }

  Widget _botonCircularTono({
    required String etiqueta,
    required VoidCallback onPressed,
    required Color colorPrimario,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: colorPrimario,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        padding: const EdgeInsets.all(14.0),
        elevation: 2,
      ),
      child: Text(
        etiqueta,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.bold,
          fontSize: 13.5,
        ),
      ),
    );
  }

  List<({Widget widget, double alturaEstimada})>
  _construirBloquesLetraConAltura({
    required String htmlRaw,
    required Color colorTextoBase,
    required Color colorAcorde,
    required Color fondoBody,
    required int semitonos,
    required bool usarBemoles,
    required double anchoDisponible,
  }) {
    String limpio = _prepararHtmlSegunModo(htmlRaw);
    var lineas = limpio.split('\n');
    while (lineas.isNotEmpty &&
        lineas.last.replaceAll(RegExp(r'<[^>]*>'), '').trim().isEmpty) {
      lineas.removeLast();
    }
    var bloques = <({Widget widget, double alturaEstimada})>[];
    final double anchoChar = _tamanoLetra * 0.62;
    final int charsPorLinea = (anchoDisponible / anchoChar).floor().clamp(
      15,
      200,
    );

    int i = 0;
    while (i < lineas.length) {
      final String lineaActual = lineas[i];
      final bool tieneAcordes = lineaActual.contains('<a>');
      final String sinEtiquetas = lineaActual
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();
      final bool esLineaSoloAcordes =
          tieneAcordes &&
          (i + 1 < lineas.length) &&
          !lineas[i + 1].contains('<a>') &&
          lineas[i + 1].trim().isNotEmpty &&
          !sinEtiquetas.contains('[');

      if (esLineaSoloAcordes) {
        final charsAcordes = _parsearLineaConEstilos(
          lineaHtml: lineaActual,
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          fondoBody: fondoBody,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        final charsLetra = _parsearLineaConEstilos(
          lineaHtml: lineas[i + 1],
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          fondoBody: fondoBody,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        final int maxLen = charsAcordes.length > charsLetra.length
            ? charsAcordes.length
            : charsLetra.length;
        var bloquesPalabra = <Widget>[];
        int col = 0;
        while (col < maxLen) {
          int inicio = col;
          while (col < maxLen) {
            final cAc = col < charsAcordes.length
                ? charsAcordes[col].char
                : ' ';
            final cLe = col < charsLetra.length ? charsLetra[col].char : ' ';
            if (cAc == ' ' && cLe == ' ' && col > inicio) break;
            col++;
          }
          while (col < maxLen) {
            final cAc = col < charsAcordes.length
                ? charsAcordes[col].char
                : ' ';
            final cLe = col < charsLetra.length ? charsLetra[col].char : ' ';
            if (cAc != ' ' || cLe != ' ') break;
            col++;
          }
          var spansArriba = <TextSpan>[];
          var spansAbajo = <TextSpan>[];
          for (int k = inicio; k < col; k++) {
            spansArriba.add(
              k < charsAcordes.length
                  ? TextSpan(
                      text: charsAcordes[k].char,
                      style: charsAcordes[k].style,
                    )
                  : const TextSpan(text: ' '),
            );
            spansAbajo.add(
              k < charsLetra.length
                  ? TextSpan(
                      text: charsLetra[k].char,
                      style: charsLetra[k].style,
                    )
                  : const TextSpan(text: ' '),
            );
          }
          bloquesPalabra.add(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: _tamanoLetra,
                      height: 1.15,
                    ),
                    children: spansArriba,
                  ),
                ),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: _tamanoLetra,
                      height: 1.25,
                    ),
                    children: spansAbajo,
                  ),
                ),
              ],
            ),
          );
        }

        final int filasEnvueltas = (maxLen / charsPorLinea).ceil().clamp(1, 10);
        final double altoBloque = (_tamanoLetra * 2.45 * filasEnvueltas) + 6.0;

        bloques.add((
          widget: Padding(
            padding: const EdgeInsets.only(bottom: 4.0),
            child: Wrap(children: bloquesPalabra),
          ),
          alturaEstimada: altoBloque,
        ));
        i += 2;
      } else {
        final charsLinea = _parsearLineaConEstilos(
          lineaHtml: lineaActual,
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          fondoBody: fondoBody,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        final int filasEnvueltas = (charsLinea.length / charsPorLinea)
            .ceil()
            .clamp(1, 10);
        final double altoBloque = _tamanoLetra * 1.45 * filasEnvueltas;

        bloques.add((
          widget: Text.rich(
            TextSpan(
              style: TextStyle(
                fontFamily: 'JetBrainsMono',
                fontSize: _tamanoLetra,
                height: 1.4,
                color: colorTextoBase,
              ),
              children: charsLinea
                  .map((c) => TextSpan(text: c.char, style: c.style))
                  .toList(),
            ),
          ),
          alturaEstimada: altoBloque,
        ));
        i += 1;
      }
    }
    return bloques;
  }

  Widget _construirVistaCarrusel({
    required Color colorTarjeta,
    required Color colorTextoPrincipal,
    required Color colorTextoSecundario,
    required Color colorAcorde,
    required Color colorBordeSuperior,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Espacio útil dentro de la tarjeta descontando márgenes, encabezado del canto e indicador inferior
        final double anchoUtil = (constraints.maxWidth - 44.0).clamp(
          180.0,
          1200.0,
        );
        final double altoUtilLetra = (constraints.maxHeight - 135.0).clamp(
          120.0,
          2000.0,
        );

        final List<
          ({
            int numeroCanto,
            String titulo,
            String autor,
            String tonoMostrar,
            int subPagina,
            int totalSubPaginas,
            List<Widget> contenido,
          })
        >
        paginasCarrusel = [];

        for (int index = 0; index < _cantosActuales.length; index++) {
          final item = _cantosActuales[index];
          final canto = item.canto;
          final int semitonosBase = TransportadorTonos.calcularSemitonos(
            item.tonoOriginal,
            _tonosGuardados[index],
          );
          final int semitonosTotales =
              (semitonosBase + _semitonosExtra[index]) % 12;
          final String tonoActualEnVivo = _obtenerTonoActual(index);
          final bool usarBemoles =
              tonoActualEnVivo.contains('b') || tonoActualEnVivo == 'F';
          final String tonoMostrar = TransportadorTonos.formatearNotacion(
            tonoActualEnVivo,
            usarLatina: ConfiguracionApp.notacionLatinaNotifier.value,
          );

          final bloques = _construirBloquesLetraConAltura(
            htmlRaw: canto.letra,
            colorTextoBase: colorTextoPrincipal,
            colorAcorde: colorAcorde,
            fondoBody: colorTarjeta,
            semitonos: semitonosTotales,
            usarBemoles: usarBemoles,
            anchoDisponible: anchoUtil,
          );

          final List<List<Widget>> subPaginas = [];
          List<Widget> paginaActual = [];
          double alturaAcumulada = 0;

          for (final b in bloques) {
            if (paginaActual.isNotEmpty &&
                alturaAcumulada + b.alturaEstimada > altoUtilLetra) {
              subPaginas.add(paginaActual);
              paginaActual = [];
              alturaAcumulada = 0;
            }
            paginaActual.add(b.widget);
            alturaAcumulada += b.alturaEstimada;
          }
          if (paginaActual.isNotEmpty) {
            subPaginas.add(paginaActual);
          }
          if (subPaginas.isEmpty) {
            subPaginas.add([const SizedBox.shrink()]);
          }

          for (int p = 0; p < subPaginas.length; p++) {
            paginasCarrusel.add((
              numeroCanto: index + 1,
              titulo: canto.titulo,
              autor: canto.autor,
              tonoMostrar: tonoMostrar,
              subPagina: p + 1,
              totalSubPaginas: subPaginas.length,
              contenido: subPaginas[p],
            ));
          }
        }

        final int indiceSeguro = _paginaActualCarrusel.clamp(
          0,
          paginasCarrusel.length - 1,
        );

        return Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: paginasCarrusel.length,
                onPageChanged: (idx) {
                  setState(() => _paginaActualCarrusel = idx);
                },
                itemBuilder: (context, idx) {
                  final pag = paginasCarrusel[idx];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colorTarjeta,
                          border: Border(
                            top: BorderSide(
                              color: colorBordeSuperior,
                              width: 4.0,
                            ),
                            left: BorderSide(
                              color: Colors.grey.withValues(alpha: 0.25),
                            ),
                            right: BorderSide(
                              color: Colors.grey.withValues(alpha: 0.25),
                            ),
                            bottom: BorderSide(
                              color: Colors.grey.withValues(alpha: 0.25),
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Encabezado limpio (solo número, título, tono y autor)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: colorBordeSuperior,
                                    radius: 13,
                                    child: Text(
                                      '${pag.numeroCanto}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${pag.titulo} - (${pag.tonoMostrar})',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colorTextoPrincipal,
                                            fontFamily: 'Poppins',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15.5,
                                          ),
                                        ),
                                        Text(
                                          pag.autor,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: colorTextoSecundario,
                                            fontFamily: 'Poppins',
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (pag.totalSubPaginas > 1)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colorBordeSuperior.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Pág. ${pag.subPagina}/${pag.totalSubPaginas}',
                                        style: TextStyle(
                                          color: colorBordeSuperior,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                          fontFamily: 'Poppins',
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Divider(
                              height: 1,
                              color: Colors.grey.withValues(alpha: 0.25),
                            ),
                            // Sub-página de letra
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: pag.contenido,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // Indicador inferior de progreso
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0),
              child: Text(
                'Diapositiva ${indiceSeguro + 1} de ${paginasCarrusel.length}  •  Canto ${paginasCarrusel[indiceSeguro].numeroCanto} de ${_cantosActuales.length}',
                style: TextStyle(
                  color: colorTextoSecundario,
                  fontSize: 12,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

    Widget _construirResumenLista() {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;

    final Color colorFondoResumen = esOscuro
        ? const Color(0xFF1E1E1E)
        : Colors.grey[300]!;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario = esOscuro
        ? Colors.white70
        : Colors.black54;
    final Color colorDivisor = esOscuro ? Colors.white12 : Colors.black12;
    final Color colorCirculoNumero = esOscuro ? colorPrimario : Colors.black87;
    final Color colorFondoTonoNormal = esOscuro
        ? const Color(0xFF2C2C2C)
        : Colors.white;
    final Color colorBordeTonoNormal = esOscuro
        ? Colors.white24
        : Colors.black26;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: colorFondoResumen,
        borderRadius: BorderRadius.circular(10.0),
        border: esOscuro ? Border.all(color: Colors.white12) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Orden del servicio (toca para ir)',
                style: TextStyle(
                  color: colorTextoPrincipal,
                  fontSize: 13.5,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 3.0,
                ),
                decoration: BoxDecoration(
                  color: colorPrimario,
                  borderRadius: BorderRadius.circular(6.0),
                ),
                child: Text(
                  '${_cantosActuales.length} cantos',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Poppins',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8.0),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _cantosActuales.length,
            separatorBuilder: (context, index) =>
                Divider(height: 6.0, thickness: 0.6, color: colorDivisor),
            itemBuilder: (context, index) {
              final item = _cantosActuales[index];
              final canto = item.canto;
              final tonoActual = _obtenerTonoActual(index);
              final bool fueModificado = tonoActual != _tonosGuardados[index];
              final String tonoMostrar = TransportadorTonos.formatearNotacion(
                tonoActual,
                usarLatina: ConfiguracionApp.notacionLatinaNotifier.value,
              );
              return InkWell(
                borderRadius: BorderRadius.circular(6.0),
                onTap: () => _irAlCanto(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4.0,
                    horizontal: 2.0,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colorCirculoNumero,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8.0),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              canto.titulo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colorTextoPrincipal,
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                                height: 1.2,
                              ),
                            ),
                            Text(
                              canto.autor,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.0,
                                color: colorTextoSecundario,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6.0),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7.0,
                          vertical: 2.0,
                        ),
                        decoration: BoxDecoration(
                          color: fueModificado
                              ? (esOscuro
                                    ? Colors.orange.withValues(alpha: 0.25)
                                    : Colors.amber[200])
                              : colorFondoTonoNormal,
                          borderRadius: BorderRadius.circular(5.0),
                          border: Border.all(
                            color: fueModificado
                                ? Colors.orange
                                : colorBordeTonoNormal,
                          ),
                        ),
                        child: Text(
                          tonoMostrar,
                          style: TextStyle(
                            color: colorTextoPrincipal,
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorIconoDrawer = esOscuro ? Colors.white : Colors.black87;
    final Color colorFondoPantalla = esOscuro
        ? const Color(0xFF121212)
        : const Color(0xFFF4F6F9);
    final Color colorTarjeta = esOscuro
        ? const Color(0xFF1E1E1E)
        : Colors.white;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario = esOscuro
        ? Colors.white70
        : Colors.black54;
    final Color colorAcorde = esOscuro
        ? const Color(0xFF7594EC)
        : const Color(0xFF232AFD);
    final Color colorBordeSuperior = ConfiguracionApp.colorAcentoNotifier.value;
    return Scaffold(
      backgroundColor: colorFondoPantalla,
      appBar: AppBar(
        backgroundColor: colorBordeSuperior,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.lista.nombreLista,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17.0,
                fontWeight: FontWeight.bold,
                fontFamily: 'Poppins',
              ),
            ),
            Text(
              _formatearFecha(widget.lista.fechaCulto),
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.0,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
        actions: [
          if (_cantosActuales.isNotEmpty)
            IconButton(
              tooltip: _modoCarrusel
                  ? 'Vista lista vertical'
                  : 'Vista carrusel',
              icon: Icon(
                _modoCarrusel
                    ? Icons.view_agenda_rounded
                    : Icons.view_carousel_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  _modoCarrusel = !_modoCarrusel;
                  _paginaActualCarrusel = 0;
                });
                if (_modoCarrusel && _pageController.hasClients) {
                  _pageController.jumpToPage(0);
                }
              },
            ),
            if (_cantosActuales.isNotEmpty)
            IconButton(
              tooltip: _soloLetra ? 'Mostrar acordes' : 'Solo letra (sin acordes)',
              icon: Icon(
                _soloLetra
                    ? Icons.music_off_rounded
                    : Icons.music_note_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                final nuevoValor = !_soloLetra;
                setState(() {
                  _soloLetra = nuevoValor;
                  if (_modoCarrusel) {
                    _paginaActualCarrusel = 0;
                  }
                });
                ConfiguracionApp.cambiarSoloLetra(nuevoValor);
                if (_modoCarrusel && _pageController.hasClients) {
                  _pageController.jumpToPage(0);
                }
              },
            ),
          if (_puedeEditar)
            IconButton(
              tooltip: 'Editar lista',
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
              onPressed: _abrirEdicionLista,
            ),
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
                          _usuarioLogueado ?? 'Alabanza Monte Sión',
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
                                onPressed: _tamanoLetra <= 10.0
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
                                onPressed: _tamanoLetra >= 24.0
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
                      Navigator.pop(context);
                      Navigator.pop(context);
                    },
                  ),
                  if (_usuarioLogueado != null)
                    ListTile(
                      leading: Icon(Icons.person, color: colorIconoDrawer),
                      title: const Text('Cuenta'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PantallaCuenta(),
                          ),
                        );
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
                            _sincronizarListaActual();
                          },
                  ),
                  ListTile(
                    leading: Icon(Icons.settings, color: colorIconoDrawer),
                    title: const Text('Configuración'),
                    onTap: () {
                      Navigator.pop(context);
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
                        final cerro =
                            await SesionUsuario.confirmarYCerrarSesion(
                              navigator.context,
                            );
                        if (cerro) {
                          await _cargarSesion();
                          if (widget.lista.visibilidad == 0) {
                            navigator.pop(); // Sale de la lista privada si cerró sesión
                          }
                        }
                      },
                    )
                  : ListTile(
                      leading: const Icon(
                        Icons.login,
                        color: Color.fromARGB(255, 55, 85, 255),
                      ),
                      title: const Text(
                        'Iniciar Sesión',
                        style: TextStyle(
                          color: Color.fromARGB(255, 55, 85, 255),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onTap: () async {
                        Navigator.pop(context);
                        final ok = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PantallaLogin(),
                          ),
                        );
                        if (ok == true) {
                          await _cargarSesion();
                        }
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: (!_modoCarrusel && _mostrarBotonArriba)
       ? FloatingActionButton.small(
           heroTag: 'btnArribaListaCantos',
           tooltip: 'Volver arriba',
           backgroundColor: colorBordeSuperior,
           foregroundColor: Colors.white,
           onPressed: _subirArriba,
           child: const Icon(Icons.keyboard_arrow_up_rounded, size: 26),
         )
       : null,
      bottomNavigationBar: (_hayCambiosSinGuardar && _puedeEditar)
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14.0,
                  vertical: 10.0,
                ),
                decoration: BoxDecoration(
                  color: colorTarjeta,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: _guardando ? null : _guardarCambiosDeTono,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.0),
                    ),
                  ),
                  icon: _guardando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Icon(Icons.save_rounded),
                  label: Text(
                    _guardando
                        ? 'Guardando cambios...'
                        : 'Guardar cambios de tono',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                      fontSize: 15.0,
                    ),
                  ),
                ),
              ),
            )
          : null,
            body: Stack(
        children: [
          if (_webController != null)
            SizedBox(
              width: 1,
              height: 1,
              child: Opacity(
                opacity: 0.01,
                child: WebViewWidget(controller: _webController!),
              ),
            ),
          _cantosActuales.isEmpty
              ? Center(
                  child: Text(
                    'Esta lista no tiene cantos asignados.',
                    style: TextStyle(
                      color: colorTextoPrincipal,
                      fontFamily: 'Poppins',
                      fontSize: 16,
                    ),
                  ),
                )
              : _modoCarrusel
              ? _construirVistaCarrusel(
                  colorTarjeta: colorTarjeta,
                  colorTextoPrincipal: colorTextoPrincipal,
                  colorTextoSecundario: colorTextoSecundario,
                  colorAcorde: colorAcorde,
                  colorBordeSuperior: colorBordeSuperior,
                )
              : RefreshIndicator(
                  color: colorBordeSuperior,
                  onRefresh: _sincronizarListaActual,
                  child: SingleChildScrollView(
                    controller: _scrollVerticalController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(10.0),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _construirResumenLista(),
                      const SizedBox(height: 16.0),
                      for (
                        int index = 0;
                        index < _cantosActuales.length;
                        index++
                      ) ...[
                        Builder(
                          builder: (context) {
                            final item = _cantosActuales[index];
                            final canto = item.canto;
                            final int semitonosBase =
                                TransportadorTonos.calcularSemitonos(
                                  item.tonoOriginal,
                                  _tonosGuardados[index],
                                );
                            final int semitonosTotales =
                                (semitonosBase + _semitonosExtra[index]) % 12;
                            final String tonoActualEnVivo = _obtenerTonoActual(
                              index,
                            );
                            final bool usarBemoles =
                                tonoActualEnVivo.contains('b') ||
                                tonoActualEnVivo == 'F';
                            final String tonoMostrar =
                                TransportadorTonos.formatearNotacion(
                                  tonoActualEnVivo,
                                  usarLatina: ConfiguracionApp
                                      .notacionLatinaNotifier
                                      .value,
                                );
                            return Container(
                              key: _llavesCantos[index],
                              margin: const EdgeInsets.only(bottom: 16.0),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: colorTarjeta,
                                    border: Border(
                                      top: const BorderSide(
                                        color: colorBordeSuperior,
                                        width: 4.0,
                                      ),
                                      left: BorderSide(
                                        color: Colors.grey.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                      right: BorderSide(
                                        color: Colors.grey.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                      bottom: BorderSide(
                                        color: Colors.grey.withValues(
                                          alpha: 0.25,
                                        ),
                                      ),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          12.0,
                                          12.0,
                                          12.0,
                                          8.0,
                                        ),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor:
                                                  colorBordeSuperior,
                                              radius: 14,
                                              child: Text(
                                                '${index + 1}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10.0),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${canto.titulo} - ($tonoMostrar)',
                                                    style: TextStyle(
                                                      color:
                                                          colorTextoPrincipal,
                                                      fontFamily: 'Poppins',
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 16.0,
                                                    ),
                                                  ),
                                                  Text(
                                                    canto.autor,
                                                    style: TextStyle(
                                                      color:
                                                          colorTextoSecundario,
                                                      fontFamily: 'Poppins',
                                                      fontSize: 12.0,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                              IconButton(
                                                tooltip: 'Ver en tono original',
                                                visualDensity:
                                                    VisualDensity.compact,
                                                icon: Icon(
                                                  Icons.open_in_new_rounded,
                                                  size: 19,
                                                  color: colorTextoSecundario,
                                                ),
                                                onPressed: () {
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          PantallaVerCanto(
                                                            canto: canto,
                                                          ),
                                                    ),
                                                  );
                                                },
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (!_soloLetra)
                                        Container(
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            border: Border(
                                              top: BorderSide(
                                                color: esOscuro
                                                    ? Colors.white12
                                                    : Colors.black12,
                                                width: 1.5,
                                              ),
                                              bottom: BorderSide(
                                                color: esOscuro
                                                    ? Colors.white12
                                                    : Colors.black12,
                                                width: 1.5,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _collapseAbierto[index] =
                                                        !_collapseAbierto[index];
                                                  });
                                                },
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 6.0,
                                                      ),
                                                  child: Center(
                                                    child: AnimatedRotation(
                                                      turns:
                                                          _collapseAbierto[index]
                                                          ? 0.5
                                                          : 0.0,
                                                      duration: const Duration(
                                                        milliseconds: 250,
                                                      ),
                                                      child: Icon(
                                                        Icons
                                                            .keyboard_arrow_down_rounded,
                                                        size: 24,
                                                        color:
                                                            colorTextoPrincipal,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              AnimatedCrossFade(
                                                firstChild: const SizedBox(
                                                  width: double.infinity,
                                                ),
                                                secondChild: Padding(
                                                  padding: const EdgeInsets.only(
                                                    top: 4.0,
                                                    bottom: 12.0,
                                                  ),
                                                  child: Wrap(
                                                    alignment:
                                                        WrapAlignment.center,
                                                    spacing: 14.0,
                                                    runSpacing: 8.0,
                                                    children: [
                                                      _botonCircularTono(
                                                        etiqueta: '- 1',
                                                        colorPrimario:
                                                            colorBordeSuperior,
                                                        onPressed: () =>
                                                            _modificarTonoEnVivo(
                                                              index,
                                                              -2,
                                                            ),
                                                      ),
                                                      _botonCircularTono(
                                                        etiqueta: '- ½',
                                                        colorPrimario:
                                                            colorBordeSuperior,
                                                        onPressed: () =>
                                                            _modificarTonoEnVivo(
                                                              index,
                                                              -1,
                                                            ),
                                                      ),
                                                      _botonCircularTono(
                                                        etiqueta: '+ ½',
                                                        colorPrimario:
                                                            colorBordeSuperior,
                                                        onPressed: () =>
                                                            _modificarTonoEnVivo(
                                                              index,
                                                              1,
                                                            ),
                                                      ),
                                                      _botonCircularTono(
                                                        etiqueta: '+ 1',
                                                        colorPrimario:
                                                            colorBordeSuperior,
                                                        onPressed: () =>
                                                            _modificarTonoEnVivo(
                                                              index,
                                                              2,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                crossFadeState:
                                                    _collapseAbierto[index]
                                                    ? CrossFadeState.showSecond
                                                    : CrossFadeState.showFirst,
                                                duration: const Duration(
                                                  milliseconds: 250,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      Padding(
                                        padding: const EdgeInsets.all(10.0),
                                        child: _construirLetraNativa(
                                          htmlRaw: canto.letra,
                                          colorTextoBase: colorTextoPrincipal,
                                          colorAcorde: colorAcorde,
                                          fondoBody: colorTarjeta,
                                          semitonos: semitonosTotales,
                                          usarBemoles: usarBemoles,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                ),
        ],
      ),
    );
  }
}
