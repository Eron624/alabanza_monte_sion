import 'dart:async';
import 'dart:convert';
import 'package:alabanza_monte_sion/clases_aux/acciones_canto.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/pantalla_crear_lista.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:alabanza_monte_sion/clases_aux/webview_linux_bridge.dart';

class PantallaVerCanto extends StatefulWidget {
  final Canto canto;

  const PantallaVerCanto({super.key, required this.canto});

  @override
  State<PantallaVerCanto> createState() => _PantallaVerCantoState();
}

class _PantallaVerCantoState extends State<PantallaVerCanto> {
  double _tamanoLetra = 13.5;
  int _semitonosExtra = 0;
  bool _collapseAbierto = false;
  bool _agregandoCanto = false;
  late Canto _cantoActual;

  Completer<String>? _completerWeb;
  WebViewController? _webController;

  @override
  void initState() {
    super.initState();
    _cantoActual = widget.canto;
    _tamanoLetra = ConfiguracionApp.tamanoLetraCantoNotifier.value;
    if (ConfiguracionApp.pantallaActivaNotifier.value) {
      WakelockPlus.enable();
    }
    ConfiguracionApp.notacionLatinaNotifier.addListener(_actualizarVista);
    ConfiguracionApp.tamanoLetraCantoNotifier.addListener(_sincronizarTamano);
  }

  @override
  void dispose() {
    ConfiguracionApp.notacionLatinaNotifier.removeListener(_actualizarVista);
    ConfiguracionApp.tamanoLetraCantoNotifier.removeListener(_sincronizarTamano);
    WakelockPlus.disable();
    super.dispose();
  }

  WebViewController _obtenerWebController() {
    if (_webController != null) return _webController!;

    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) async {
            if (_completerWeb == null || _completerWeb!.isCompleted) return;
            try {
              final raw = await _webController!
                  .runJavaScriptReturningResult('document.body.innerText');
              String texto = raw.toString();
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
    _webController = ctrl;
    return ctrl;
  }

  void _actualizarVista() {
    if (mounted) setState(() {});
  }

  void _sincronizarTamano() {
    if (mounted) {
      setState(() {
        _tamanoLetra = ConfiguracionApp.tamanoLetraCantoNotifier.value;
      });
    }
  }

  void _cambiarTamanoLetra(double delta) {
    final nuevo = (_tamanoLetra + delta).clamp(10.0, 24.0);
    setState(() => _tamanoLetra = nuevo);
    ConfiguracionApp.cambiarTamanoLetraCanto(nuevo);
  }

  void _modificarTonoEnVivo(int deltaSemitonos) {
    setState(() {
      _semitonosExtra = (_semitonosExtra + deltaSemitonos) % 12;
    });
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
          resultado.add((char: texto[i], style: TextStyle(color: colorTextoBase)));
        }
      }

      final etiqueta = match.group(0)!;
      if (etiqueta.startsWith('<a>')) {
        final acordeOrig = etiqueta.replaceAll('<a>', '').replaceAll('</a>', '');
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
        final bgMatch = RegExp(r'background-color:\s*(rgb\([^)]+\))').firstMatch(etiqueta);
        final colorMatch = RegExp(r'(?<!background-)color:\s*(rgb\([^)]+\))').firstMatch(etiqueta);
        final bgColor = _parsearRgb(bgMatch?.group(1));
        final fgColor = _parsearRgb(colorMatch?.group(1));

        final contenido = etiqueta
            .replaceFirst(RegExp(r'^<span[^>]*>'), '')
            .replaceFirst(RegExp(r'</span>$'), '')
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
        resultado.add((char: resto[i], style: TextStyle(color: colorTextoBase)));
      }
    }
    return resultado;
  }

  Widget _construirLetraNativa({
    required String htmlRaw,
    required Color colorTextoBase,
    required Color colorAcorde,
    required int semitonos,
    required bool usarBemoles,
  }) {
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

    var lineas = limpio.split('\n');
    var widgetsLineas = <Widget>[];
    int i = 0;

    while (i < lineas.length) {
      final String lineaActual = lineas[i];
      final bool tieneAcordes = lineaActual.contains('<a>');
      final String sinEtiquetas =
          lineaActual.replaceAll(RegExp(r'<[^>]*>'), '').trim();
      final bool esLineaSoloAcordes = tieneAcordes &&
          (i + 1 < lineas.length) &&
          !lineas[i + 1].contains('<a>') &&
          lineas[i + 1].trim().isNotEmpty &&
          !sinEtiquetas.contains('[');

      if (esLineaSoloAcordes) {
        final charsAcordes = _parsearLineaConEstilos(
          lineaHtml: lineaActual,
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        final charsLetra = _parsearLineaConEstilos(
          lineaHtml: lineas[i + 1],
          colorTextoBase: colorTextoBase,
          colorAcorde: colorAcorde,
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
            final cAc = col < charsAcordes.length ? charsAcordes[col].char : ' ';
            final cLe = col < charsLetra.length ? charsLetra[col].char : ' ';
            if (cAc == ' ' && cLe == ' ' && col > inicio) break;
            col++;
          }
          while (col < maxLen) {
            final cAc = col < charsAcordes.length ? charsAcordes[col].char : ' ';
            final cLe = col < charsLetra.length ? charsLetra[col].char : ' ';
            if (cAc != ' ' || cLe != ' ') break;
            col++;
          }

          var spansArriba = <TextSpan>[];
          var spansAbajo = <TextSpan>[];

          for (int k = inicio; k < col; k++) {
            if (k < charsAcordes.length) {
              spansArriba.add(
                TextSpan(text: charsAcordes[k].char, style: charsAcordes[k].style),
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
                      fontFamily: 'monospace',
                      fontSize: _tamanoLetra,
                      height: 1.15,
                    ),
                    children: spansArriba,
                  ),
                ),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
fontFamily: 'monospace',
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
          semitonos: semitonos,
          usarBemoles: usarBemoles,
        );
        widgetsLineas.add(
          Text.rich(
            TextSpan(
              style: TextStyle(
                fontFamily: 'monospace',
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

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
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
    const Color colorPrimario = Color.fromARGB(255, 55, 85, 255);
    final String tonoActualEnVivo = TransportadorTonos.transportarAcorde(
      widget.canto.tono,
      _semitonosExtra,
      usarBemoles: widget.canto.tono.contains('b') || widget.canto.tono == 'F',
    );
    final bool usarBemoles =
        tonoActualEnVivo.contains('b') || tonoActualEnVivo == 'F';
    final String tonoMostrar = TransportadorTonos.formatearNotacion(
      tonoActualEnVivo,
      usarLatina: ConfiguracionApp.notacionLatinaNotifier.value,
    );
    return Scaffold(
      backgroundColor: colorFondoPantalla,
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.canto.titulo,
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
              widget.canto.autor,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.0,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Reducir letra',
            onPressed: _tamanoLetra <= 10.0
                ? null
                : () => _cambiarTamanoLetra(-1.5),
            icon: const Icon(Icons.text_decrease_rounded, color: Colors.white),
          ),
          IconButton(
            tooltip: 'Aumentar letra',
            onPressed: _tamanoLetra >= 24.0
                ? null
                : () => _cambiarTamanoLetra(1.5),
            icon: const Icon(Icons.text_increase_rounded, color: Colors.white),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          decoration: BoxDecoration(
            color: colorTarjeta,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 6,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _agregandoCanto
                      ? null
                      : () => AccionesCanto.mostrarDialogoAgregarALista(
                          context: context,
                          canto: widget.canto,
                          tonoPreseleccionado: tonoActualEnVivo,
                          obtenerWebController: _obtenerWebController,
                          registrarCompleter: (c) => _completerWeb = c,
                          onEstadoCarga: (val) {
                            if (mounted) setState(() => _agregandoCanto = val);
                          },
                        ),
                  icon: const Icon(Icons.playlist_add_rounded, size: 18),
                  label: const Text(
                    'Agregar a lista',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PantallaCrearLista(cantoInicial: widget.canto, tonoInicial: tonoActualEnVivo,),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colorPrimario,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text(
                    'Crear lista nueva',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
          Column(
            children: [
              if (_agregandoCanto) const LinearProgressIndicator(minHeight: 3),
              Expanded(
                child: RepaintBoundary(
                  child: RefreshIndicator(
                    color: colorPrimario,
                    onRefresh: () async {
                      final ok = await SincronizadorApp.sincronizarTodo(
                        context,
                      );
                      if (ok && mounted) {
                        final todos = await BaseDatosLocal.instancia
                            .consultarTodosLosCantos();
                        final actualizado = todos
                            .where((c) => c.idcantos == _cantoActual.idcantos)
                            .firstOrNull;
                        if (actualizado != null) {
                          setState(() => _cantoActual = actualizado);
                        }
                      }
                    },
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(10.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10.0),
                      child: Container(
                        decoration: BoxDecoration(
                          color: colorTarjeta,
                          border: Border(
                            top: const BorderSide(
                              color: colorPrimario,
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
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12.0,
                                12.0,
                                12.0,
                                8.0,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${widget.canto.titulo} - ($tonoMostrar)',
                                          style: TextStyle(
                                            color: colorTextoPrincipal,
                                            fontFamily: 'Poppins',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 17.0,
                                          ),
                                        ),
                                        Text(
                                          widget.canto.autor,
                                          style: TextStyle(
                                            color: colorTextoSecundario,
                                            fontFamily: 'Poppins',
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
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
                                      setState(
                                        () => _collapseAbierto =
                                            !_collapseAbierto,
                                      );
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 6.0,
                                      ),
                                      child: Center(
                                        child: AnimatedRotation(
                                          turns: _collapseAbierto ? 0.5 : 0.0,
                                          duration: const Duration(
                                            milliseconds: 250,
                                          ),
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 24,
                                            color: colorTextoPrincipal,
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
                                        alignment: WrapAlignment.center,
                                        spacing: 14.0,
                                        runSpacing: 8.0,
                                        children: [
                                          _botonCircularTono(
                                            etiqueta: '- 1',
                                            colorPrimario: colorPrimario,
                                            onPressed: () =>
                                                _modificarTonoEnVivo(-2),
                                          ),
                                          _botonCircularTono(
                                            etiqueta: '- ½',
                                            colorPrimario: colorPrimario,
                                            onPressed: () =>
                                                _modificarTonoEnVivo(-1),
                                          ),
                                          _botonCircularTono(
                                            etiqueta: '+ ½',
                                            colorPrimario: colorPrimario,
                                            onPressed: () =>
                                                _modificarTonoEnVivo(1),
                                          ),
                                          _botonCircularTono(
                                            etiqueta: '+ 1',
                                            colorPrimario: colorPrimario,
                                            onPressed: () =>
                                                _modificarTonoEnVivo(2),
                                          ),
                                        ],
                                      ),
                                    ),
                                    crossFadeState: _collapseAbierto
                                        ? CrossFadeState.showSecond
                                        : CrossFadeState.showFirst,
                                    duration: const Duration(milliseconds: 250),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10.0),
                              child: _construirLetraNativa(
                                htmlRaw: widget.canto.letra,
                                colorTextoBase: colorTextoPrincipal,
                                colorAcorde: colorAcorde,
                                semitonos: _semitonosExtra,
                                usarBemoles: usarBemoles,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
