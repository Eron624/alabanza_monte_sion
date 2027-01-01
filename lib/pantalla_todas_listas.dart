import 'dart:async';
import 'dart:convert';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todas_listas.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:alabanza_monte_sion/pantalla_crear_lista.dart';
import 'package:alabanza_monte_sion/pantalla_lista_cantos.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PantallaTodasListas extends StatefulWidget {
  const PantallaTodasListas({super.key});

  @override
  State<PantallaTodasListas> createState() => _PantallaTodasListasState();
}

class _PantallaTodasListasState extends State<PantallaTodasListas> {
  List<ListaAlabanza> _listas = [];
  bool _cargando = true;
  bool _abriendoLista = false;
  bool _eliminando = false;
  bool _puedeEditar = false;
  int? _indiceExpandido;
  final ScrollController _scrollController = ScrollController();
  bool _mostrarBotonArriba = false;

  Completer<String>? _completerWeb;
  WebViewController? _webController;

  @override
  void initState() {
    super.initState();
    _cargarListas();
    SesionUsuario.usuarioNotifier.addListener(_cargarListas);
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
    SesionUsuario.usuarioNotifier.removeListener(_cargarListas);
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

  Future<void> _cargarListas() async {
    final res = await BaseDatosLocal.instancia.consultarListasDisponibles();
    final permiso = await SesionUsuario.puedeEditar();
    if (mounted) {
      setState(() {
        _listas = res;
        _puedeEditar = permiso;
        _cargando = false;
      });
    }
  }

  String _formatearFechaCorta(String fechaIso) {
    final fecha = DateTime.tryParse(fechaIso);
    if (fecha == null) return fechaIso;

    const meses = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];

    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = meses[fecha.month - 1];
    return '$dia $mes ${fecha.year}';
  }

  Future<void> _abrirLista(ListaAlabanza lista) async {
    if (_abriendoLista) return;
    setState(() => _abriendoLista = true);

    try {
      final cantos = await BaseDatosLocal.instancia.consultarCantosDeLista(
        lista.idlistas,
      );

      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PantallaListaCantos(
            lista: lista,
            cantos: cantos,
          ),
        ),
      );

      _cargarListas();
    } finally {
      if (mounted) {
        setState(() => _abriendoLista = false);
      }
    }
  }

  Future<void> _editarLista(ListaAlabanza lista) async {
    if (_abriendoLista) return;
    setState(() => _abriendoLista = true);

    try {
      final cantos = await BaseDatosLocal.instancia.consultarCantosDeLista(
        lista.idlistas,
      );

      if (!mounted) return;
      final editada = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => PantallaCrearLista(
            listaEditar: lista,
            cantosEditar: cantos,
          ),
        ),
      );

      if (editada == true) {
        _cargarListas();
      }
    } finally {
      if (mounted) {
        setState(() => _abriendoLista = false);
      }
    }
  }

  Future<void> _confirmarYEliminarLista(ListaAlabanza lista) async {
    if (!_puedeEditar || _eliminando) return;
    final messenger = ScaffoldMessenger.of(context);

    final bool? confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'Eliminar Lista',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          content: Text(
            '¿Estás seguro de que deseas eliminar "${lista.nombreLista}"? Esta acción no se puede deshacer.',
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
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
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmar != true) return;

    // 1. Si es una lista local (ID negativo), se borra directo de SQLite sin ir al servidor
    if (lista.idlistas < 0) {
      await BaseDatosLocal.instancia.eliminarListaTemporalLocal(lista.idlistas);

      if (mounted) {
        setState(
          () => _indiceExpandido = null,
        ); // Nota: Omite esta línea en pantalla_busqueda.dart
      }
      await _cargarListas(); // Nota: En pantalla_busqueda.dart usa: await _cargarDatosIniciales(); _filtrarListas();

      messenger.showSnackBar(
        const SnackBar(
          content: Text('Lista local eliminada correctamente'),
          backgroundColor: Colors.green,
        ),
      );
      return;
    }

    // 2. Si es una lista del servidor (ID positivo), continúa con el flujo normal de red
    setState(() => _eliminando = true);

    try {
      final ctrl = _obtenerWebController();
      try {
        await ctrl.runJavaScript('document.body.innerText = "";');
      } catch (_) {}

      _completerWeb = Completer<String>();
      final uri = Uri.https(
        'alabanzamontesion.gt.tc',
        '/alabanza/includes/php/api_guardar_lista.php',
        {
          'accion': 'eliminar',
          'idlistas': lista.idlistas.toString(),
          'i': '1',
        },
      );

      await ctrl.loadRequest(uri);
      final respStr =
          await _completerWeb!.future.timeout(const Duration(seconds: 20));
      final respJson = json.decode(respStr);

      if (respJson['success'] == true) {
        await BaseDatosLocal.instancia.eliminarListaLocal(lista.idlistas);

        await NotificadorCambiosFirebase.notificarCambioLista(
          idlistas: lista.idlistas,
          nombreLista: lista.nombreLista,
          tipoCambio: 'eliminada',
        );

        if (mounted) {
          setState(() => _indiceExpandido = null);
        }
        await _cargarListas();

        messenger.showSnackBar(
          const SnackBar(
            content: Text('Lista eliminada correctamente'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception(respJson['message'] ?? 'No se pudo eliminar la lista');
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Error al eliminar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _eliminando = false);
      }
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
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;

    return Scaffold(
      backgroundColor: colorFondoPantalla,
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Todos los Servicios',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18.0,
                fontWeight: FontWeight.bold,
                fontFamily: 'Poppins',
              ),
            ),
            Text(
              '${_listas.length} listas disponibles',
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
           heroTag: 'btnArribaTodasListas',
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
              : _listas.isEmpty
                  ? Center(
                      child: Text(
                        'No hay listas sincronizadas todavía.',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          color: colorTextoPrincipal,
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        if (_abriendoLista || _eliminando)
                          const LinearProgressIndicator(minHeight: 3),

                        // Encabezado fijo de la tabla (Lista/Servicio | Fecha)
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
                            color: esOscuro ? Colors.white12 : Colors.black26,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'LISTA / SERVICIO',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.bold,
                                fontSize: 12.0,
                                color: colorTextoPrincipal,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 96,
                            child: Text(
                              'FECHA',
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
                      child: RefreshIndicator(
                        color: colorPrimario,
                        onRefresh: () async {
                          final ok = await SincronizadorApp.sincronizarTodo(
                            context,
                          );
                          if (ok) await _cargarListas();
                        },
                      child: ListView.separated(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: _listas.length,
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          color: esOscuro ? Colors.white12 : Colors.black12,
                        ),
                        itemBuilder: (context, index) {
                          final lista = _listas[index];
                          final bool esPrivada = lista.visibilidad == 0;
                          final bool estaAbierto = _indiceExpandido == index;
                          return Container(
                            color: index.isEven
                                ? colorTarjeta
                                : colorFilaAlterna,
                            child: Column(
                              children: [
                                // Fila principal clicable
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _indiceExpandido = estaAbierto
                                          ? null
                                          : index;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14.0,
                                      vertical: 13.0,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Row(
                                            children: [
                                              if (esPrivada) ...[
                                                const Icon(
                                                  Icons.lock_outline_rounded,
                                                  size: 16,
                                                  color: Colors.orange,
                                                ),
                                                const SizedBox(width: 6),
                                              ],
                                              Expanded(
                                                child: Text(
                                                  lista.nombreLista,
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13.5,
                                                    color: colorTextoPrincipal,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          width: 96,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4.0,
                                            horizontal: 6.0,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colorPrimario.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              6.0,
                                            ),
                                          ),
                                          child: Text(
                                            _formatearFechaCorta(
                                              lista.fechaCulto,
                                            ),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11.0,
                                              color: colorPrimario,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                // Collapse con las opciones: Ver lista, Editar y Eliminar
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
                                          onPressed: () => _abrirLista(lista),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: colorPrimario,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                          ),
                                          icon: const Icon(
                                            Icons.visibility_rounded,
                                            size: 18,
                                          ),
                                          label: const Text(
                                            'Ver lista',
                                            style: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (_puedeEditar) ...[
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _editarLista(lista),
                                            icon: const Icon(
                                              Icons.edit_rounded,
                                              size: 18,
                                            ),
                                            label: const Text(
                                              'Editar',
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: _eliminando
                                                ? null
                                                : () =>
                                                      _confirmarYEliminarLista(
                                                        lista,
                                                      ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: Colors.red,
                                              side: const BorderSide(
                                                color: Colors.red,
                                              ),
                                            ),
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                            ),
                                            label: const Text(
                                              'Eliminar',
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  crossFadeState: estaAbierto
                                      ? CrossFadeState.showSecond
                                      : CrossFadeState.showFirst,
                                  duration: const Duration(milliseconds: 220),
                                ),
                              ],
                            ),
                          );
                        },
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
