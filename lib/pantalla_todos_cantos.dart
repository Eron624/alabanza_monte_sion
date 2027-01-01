import 'dart:async';
import 'dart:convert';
import 'package:alabanza_monte_sion/clases_aux/acciones_canto.dart';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/pantalla_crear_lista.dart';
import 'package:alabanza_monte_sion/pantalla_ver_canto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PantallaTodosCantos extends StatefulWidget {
  const PantallaTodosCantos({super.key});

  @override
  State<PantallaTodosCantos> createState() => _PantallaTodosCantosState();
}

class _PantallaTodosCantosState extends State<PantallaTodosCantos> {
  List<Canto> _cantos = [];
  bool _cargando = true;
  bool _agregandoCanto = false;
  int? _indiceExpandido;
  final ScrollController _scrollController = ScrollController();
  bool _mostrarBotonArriba = false;

  Completer<String>? _completerWeb;
  WebViewController? _webController;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
    _scrollController.addListener(_alHacerScroll);
  }

  void _alHacerScroll() {
    final mostrar =
        _scrollController.hasClients && _scrollController.offset > 350;
    if (mostrar != _mostrarBotonArriba && mounted) {
      setState(() => _mostrarBotonArriba = mostrar);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_alHacerScroll);
    _scrollController.dispose();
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

  Future<void> _cargarDatos() async {
    final lista = await BaseDatosLocal.instancia.consultarTodosLosCantos();
    if (mounted) {
      setState(() {
        _cantos = lista;
        _cargando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorFondoPantalla =
        esOscuro ? const Color(0xFF121212) : const Color(0xFFF4F6F9);
    final Color colorTarjeta =
        esOscuro ? const Color(0xFF1E1E1E) : Colors.white;
    final Color colorFilaAlterna =
        esOscuro ? const Color(0xFF252525) : const Color(0xFFF9FAFC);
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario =
        esOscuro ? Colors.white70 : Colors.black54;
    const Color colorPrimario = Color.fromARGB(255, 55, 85, 255);

    return Scaffold(
      backgroundColor: colorFondoPantalla,
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Todos los Cantos',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18.0,
                fontWeight: FontWeight.bold,
                fontFamily: 'Poppins',
              ),
            ),
            Text(
              '${_cantos.length} cantos registrados',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.0,
                fontFamily: 'Poppins',
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _mostrarBotonArriba
       ? FloatingActionButton.small(
           heroTag: 'btnArribaTodosCantos',
           tooltip: 'Volver arriba',
           backgroundColor: colorPrimario,
           foregroundColor: Colors.white,
           onPressed: () {
             _scrollController.animateTo(
               0,
               duration: const Duration(milliseconds: 450),
               curve: Curves.easeOutCubic,
             );
           },
           child: const Icon(Icons.keyboard_arrow_up_rounded, size: 26),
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
          _cargando
              ? const Center(child: CircularProgressIndicator())
              : _cantos.isEmpty
                  ? Center(
                      child: Text(
                        'No hay cantos sincronizados todavía.',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          color: colorTextoPrincipal,
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        if (_agregandoCanto)
                          const LinearProgressIndicator(minHeight: 3),

                        // Encabezado fijo de la tabla (Título | Autor | Tono)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14.0,
                            vertical: 12.0,
                          ),
                          decoration: BoxDecoration(
                            color: esOscuro
                                ? const Color(0xFF2A2A2A)
                                : Colors.grey[300],
                            border: Border(
                              bottom: BorderSide(
                                color:
                                    esOscuro ? Colors.white12 : Colors.black26,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 5,
                                child: Text(
                                  'TÍTULO',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.0,
                                    color: colorTextoPrincipal,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Text(
                                  'AUTOR',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.0,
                                    color: colorTextoPrincipal,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 54,
                                child: Text(
                                  'TONO',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12.0,
                                    color: colorTextoPrincipal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Filas de la tabla con Collapse desplegable
                        Expanded(
                          child: ValueListenableBuilder<bool>(
                            valueListenable:
                                ConfiguracionApp.notacionLatinaNotifier,
                            builder: (context, usarLatina, _) {
                          return RefreshIndicator(
                            color: colorPrimario,
                            onRefresh: () async {
                              final ok = await SincronizadorApp.sincronizarTodo(
                                context,
                              );
                              if (ok) await _cargarDatos();
                            },
                            child: ListView.separated(
                              controller: _scrollController,
                              physics: const AlwaysScrollableScrollPhysics(),
                                itemCount: _cantos.length,
                                separatorBuilder: (context, index) => Divider(
                                  height: 1,
                                  color: esOscuro
                                      ? Colors.white12
                                      : Colors.black12,
                                ),
                                itemBuilder: (context, index) {
                                  final canto = _cantos[index];
                                  final bool estaAbierto =
                                      _indiceExpandido == index;
                                  final String tonoMostrar =
                                      TransportadorTonos.formatearNotacion(
                                    canto.tono,
                                    usarLatina: usarLatina,
                                  );

                                  return Container(
                                    color: index.isEven
                                        ? colorTarjeta
                                        : colorFilaAlterna,
                                    child: Column(
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            setState(() {
                                              _indiceExpandido =
                                                  estaAbierto ? null : index;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14.0,
                                              vertical: 12.0,
                                          ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              flex: 5,
                                              child: Text(
                                                canto.titulo,
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13.5,
                                                  color: colorTextoPrincipal,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              flex: 4,
                                              child: Text(
                                                canto.autor,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 12.0,
                                                  color: colorTextoSecundario,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              width: 54,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 3.0,
                                                    horizontal: 4.0,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: colorPrimario.withValues(
                                                  alpha: 0.12,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(6.0),
                                              ),
                                              child: Text(
                                                tonoMostrar,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12.0,
                                                  color: colorPrimario,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    // Collapse con las 3 opciones al tocar el canto
                                    AnimatedCrossFade(
                                      firstChild: const SizedBox(
                                        width: double.infinity,
                                      ),
                                      secondChild: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.fromLTRB(
                                          14.0,
                                          6.0,
                                          14.0,
                                          14.0,
                                        ),
                                        decoration: BoxDecoration(
                                          color: esOscuro
                                              ? Colors.black26
                                              : Colors.blueGrey.withValues(
                                                  alpha: 0.06,
                                                ),
                                        ),
                                        child: Wrap(
                                          spacing: 8.0,
                                          runSpacing: 8.0,
                                          alignment: WrapAlignment.center,
                                          children: [
                                            ElevatedButton.icon(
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
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: colorPrimario,
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 8,
                                                    ),
                                              ),
                                              icon: const Icon(
                                                Icons.visibility_rounded,
                                                size: 18,
                                              ),
                                              label: const Text(
                                                'Ver canto completo',
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: _agregandoCanto
                                                  ? null
                                                  : () => AccionesCanto.mostrarDialogoAgregarALista(
                                                      context: context,
                                                      canto: canto,
                                                      obtenerWebController:
                                                          _obtenerWebController,
                                                      registrarCompleter: (c) =>
                                                          _completerWeb = c,
                                                      onEstadoCarga: (val) {
                                                        if (mounted) {
                                                          setState(() => _agregandoCanto = val,);
                                                        }
                                                      },
                                                    ),
                                              icon: const Icon(
                                                Icons.playlist_add_rounded,
                                                size: 18,
                                              ),
                                              label: const Text(
                                                'Agregar a lista',
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        PantallaCrearLista(
                                                          cantoInicial: canto,
                                                        ),
                                                  ),
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.add_circle_outline,
                                                size: 18,
                                              ),
                                              label: const Text(
                                                'Crear lista nueva',
                                                style: TextStyle(
                                                  fontFamily: 'Poppins',
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      crossFadeState: estaAbierto
                                          ? CrossFadeState.showSecond
                                          : CrossFadeState.showFirst,
                                      duration: const Duration(
                                        milliseconds: 220,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }
}
