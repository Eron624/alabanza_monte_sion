import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/acciones_canto.dart';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todas_listas.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:alabanza_monte_sion/pantalla_crear_lista.dart';
import 'package:alabanza_monte_sion/pantalla_lista_cantos.dart';
import 'package:alabanza_monte_sion/pantalla_ver_canto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PantallaBusqueda extends StatefulWidget {
  const PantallaBusqueda({super.key});

  @override
  State<PantallaBusqueda> createState() => _PantallaBusquedaState();
}

class _PantallaBusquedaState extends State<PantallaBusqueda> {
  // 0 = Cantos, 1 = Listas
  int _modoBusqueda = 0;
  bool _cargando = true;
  bool _filtrosAbiertos = false;
  bool _agregandoCanto = false;
  bool _puedeEditar = false;
  bool _eliminando = false;


  // Datos base desde SQLite
  List<Canto> _todosCantos = [];
  List<ListaAlabanza> _todasListas = [];
  List<String> _todasEtiquetas = [];
  Map<int, List<int>> _mapaCantosPorLista = {};

  // Filtros para CANTOS
  final _textoCantoCtrl = TextEditingController();
  final Set<int> _velocidadesSeleccionadas =
      {}; // 0=Indefinido, 1=Rápido, 2=Lento
  final List<String> _etiquetasSeleccionadas = [];
  String? _tonoDestino;
  bool _ordenAleatorio = false;
  bool _mostrarLetra = false;
  List<Canto> _resultadosCantos = [];

  // Filtros para LISTAS
  final _textoListaCtrl = TextEditingController();
  int? _idCantoEnListaFiltro;
  String? _fechaListaFiltro;
  List<ListaAlabanza> _resultadosListas = [];

  Completer<String>? _completerWeb;
  WebViewController? _webController;

  @override
  void initState() {
    super.initState();
    _cargarDatosIniciales();
  }

  @override
  void dispose() {
    _textoCantoCtrl.dispose();
    _textoListaCtrl.dispose();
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
              final raw = await _webController!.runJavaScriptReturningResult(
                'document.body.innerText',
              );
              String texto = raw.toString();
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
    _webController = ctrl;
    return ctrl;
  }

  Future<void> _cargarDatosIniciales() async {
    final cantos = await BaseDatosLocal.instancia.consultarTodosLosCantos();
    final listas = await BaseDatosLocal.instancia.consultarListasDisponibles();
    final etiquetas = await BaseDatosLocal.instancia.consultarTodasEtiquetas();
    final mapa = await BaseDatosLocal.instancia.consultarMapaCantosPorLista();
    final permiso = await SesionUsuario.puedeEditar();

    if (mounted) {
      setState(() {
        _todosCantos = cantos;
        _todasListas = listas;
        _todasEtiquetas = etiquetas;
        _mapaCantosPorLista = mapa;
        _resultadosCantos = cantos;
        _resultadosListas = listas;
        _cargando = false;
        _puedeEditar = permiso;
      });
    }
  }

  String _limpiarHtmlParaBusqueda(String html) {
    return html.replaceAll(RegExp(r'<[^>]*>'), ' ').toLowerCase();
  }

  void _filtrarCantos() {
    final query = _textoCantoCtrl.text.trim().toLowerCase();

    final List<Canto> filtrados = _todosCantos.where((canto) {
      if (query.isNotEmpty) {
        final coincideTitulo = canto.titulo.toLowerCase().contains(query);
        final coincideAutor = canto.autor.toLowerCase().contains(query);
        final coincideLetra = _limpiarHtmlParaBusqueda(canto.letra)
            .contains(query);
        if (!coincideTitulo && !coincideAutor && !coincideLetra) return false;
      }

      if (_velocidadesSeleccionadas.isNotEmpty &&
          !_velocidadesSeleccionadas.contains(canto.velocidad)) {
        return false;
      }

      if (_etiquetasSeleccionadas.isNotEmpty) {
        for (final req in _etiquetasSeleccionadas) {
          if (!canto.etiquetas.contains(req)) return false;
        }
      }

      return true;
    }).toList();

    if (_ordenAleatorio) {
      filtrados.shuffle();
    }

    setState(() => _resultadosCantos = filtrados);
  }

  void _filtrarListas() {
    final query = _textoListaCtrl.text.trim().toLowerCase();

    final filtradas = _todasListas.where((lista) {
      if (query.isNotEmpty &&
          !lista.nombreLista.toLowerCase().contains(query)) {
        return false;
      }

      if (_idCantoEnListaFiltro != null) {
        final cantosDeEstaLista = _mapaCantosPorLista[lista.idlistas] ?? [];
        if (!cantosDeEstaLista.contains(_idCantoEnListaFiltro)) return false;
      }

      if (_fechaListaFiltro != null &&
          !lista.fechaCulto.startsWith(_fechaListaFiltro!)) {
        return false;
      }

      return true;
    }).toList();

    setState(() => _resultadosListas = filtradas);
  }

  void _limpiarFiltros() {
    setState(() {
      if (_modoBusqueda == 0) {
        _textoCantoCtrl.clear();
        _velocidadesSeleccionadas.clear();
        _etiquetasSeleccionadas.clear();
        _tonoDestino = null;
        _ordenAleatorio = false;
        _mostrarLetra = false;
        _resultadosCantos = _todosCantos;
      } else {
        _textoListaCtrl.clear();
        _idCantoEnListaFiltro = null;
        _fechaListaFiltro = null;
        _resultadosListas = _todasListas;
      }
    });
  }

  Future<void> _editarLista(ListaAlabanza lista) async {
    final cantos = await BaseDatosLocal.instancia.consultarCantosDeLista(
      lista.idlistas,
    );

    if (!mounted) return;
    final editada = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PantallaCrearLista(listaEditar: lista, cantosEditar: cantos),
      ),
    );

    if (editada == true) {
      await _cargarDatosIniciales();
      _filtrarListas();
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

      if (mounted) {}
      await _cargarDatosIniciales(); // Nota: En pantalla_busqueda.dart usa: await _cargarDatosIniciales();
      _filtrarListas();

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
        {'accion': 'eliminar', 'idlistas': lista.idlistas.toString(), 'i': '1'},
      );

      await ctrl.loadRequest(uri);
      final respStr = await _completerWeb!.future.timeout(
        const Duration(seconds: 20),
      );
      final respJson = json.decode(respStr);

      if (respJson['success'] == true) {
        await BaseDatosLocal.instancia.eliminarListaLocal(lista.idlistas);

        await NotificadorCambiosFirebase.notificarCambioLista(
          idlistas: lista.idlistas,
          nombreLista: lista.nombreLista,
          tipoCambio: 'eliminada',
        );
        
        await _cargarDatosIniciales();
        _filtrarListas();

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

  Future<void> _abrirSelectorEtiquetas() async {
    String filtroEtiq = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final visibles = _todasEtiquetas
                .where(
                  (e) => e.toLowerCase().contains(filtroEtiq.toLowerCase()),
                )
                .toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.65,
              maxChildSize: 0.9,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Column(
                    children: [
                      const Text(
                        'Seleccionar Etiquetas',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Filtrar etiquetas...',
                          prefixIcon: const Icon(Icons.label_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 8,
                          ),
                        ),
                        onChanged: (v) => setModalState(() => filtroEtiq = v),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollCtrl,
                          itemCount: visibles.length,
                          itemBuilder: (_, idx) {
                            final etiq = visibles[idx];
                            final marcada = _etiquetasSeleccionadas.contains(
                              etiq,
                            );
                            return CheckboxListTile(
                              title: Text(etiq),
                              value: marcada,
                              onChanged: (val) {
                                setModalState(() {
                                  if (val == true) {
                                    _etiquetasSeleccionadas.add(etiq);
                                  } else {
                                    _etiquetasSeleccionadas.remove(etiq);
                                  }
                                });
                                _filtrarCantos();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _abrirSelectorCantoParaLista() async {
    String q = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtrados = _todosCantos
                .where(
                  (c) =>
                      c.titulo.toLowerCase().contains(q.toLowerCase()) ||
                      c.autor.toLowerCase().contains(q.toLowerCase()),
                )
                .toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.7,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Column(
                    children: [
                      const Text(
                        'Filtrar listas que contengan:',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Buscar canto...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onChanged: (v) => setModalState(() => q = v),
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollCtrl,
                          itemCount: filtrados.length,
                          itemBuilder: (_, idx) {
                            final c = filtrados[idx];
                            return ListTile(
                              title: Text(c.titulo),
                              subtitle: Text(c.autor),
                              onTap: () {
                                setState(
                                  () => _idCantoEnListaFiltro = c.idcantos,
                                );
                                _filtrarListas();
                                Navigator.pop(ctx);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final bool usarLatina = ConfiguracionApp.notacionLatinaNotifier.value;
    final Color colorFondo = esOscuro
        ? const Color(0xFF121212)
        : const Color(0xFFF4F6F9);
    final Color colorTarjeta = esOscuro
        ? const Color(0xFF1E1E1E)
        : Colors.white;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario = esOscuro
        ? Colors.white70
        : Colors.black54;
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;
    return Scaffold(
      backgroundColor: colorFondo,
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Búsqueda',
          style: TextStyle(
            color: Colors.white,
            fontSize: 19.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Limpiar filtros',
            onPressed: _limpiarFiltros,
            icon: const Icon(Icons.filter_alt_off_rounded, color: Colors.white),
          ),
        ],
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
          _cargando
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    if (_agregandoCanto)
                      const LinearProgressIndicator(minHeight: 3),
                    Container(
                      padding: const EdgeInsets.all(12.0),
                      decoration: BoxDecoration(
                        color: colorTarjeta,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton(
                            segments: const [
                              ButtonSegment(
                                value: 0,
                                label: Text('Cantos'),
                                icon: Icon(Icons.music_note_rounded),
                              ),
                              ButtonSegment(
                                value: 1,
                                label: Text('Listas'),
                                icon: Icon(Icons.list_alt_rounded),
                              ),
                            ],
                            selected: {_modoBusqueda},
                            onSelectionChanged: (sel) {
                              setState(() => _modoBusqueda = sel.first);
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _modoBusqueda == 0
                                      ? _textoCantoCtrl
                                      : _textoListaCtrl,
                                  decoration: InputDecoration(
                                    hintText: _modoBusqueda == 0
                                        ? 'Título, autor o frase de letra...'
                                        : 'Buscar lista por título...',
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      onPressed: () {
                                        if (_modoBusqueda == 0) {
                                          _textoCantoCtrl.clear();
                                          _filtrarCantos();
                                        } else {
                                          _textoListaCtrl.clear();
                                          _filtrarListas();
                                        }
                                      },
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                  ),
                                  onChanged: (_) => _modoBusqueda == 0
                                      ? _filtrarCantos()
                                      : _filtrarListas(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                onPressed: () {
                                  setState(
                                    () => _filtrosAbiertos = !_filtrosAbiertos,
                                  );
                                },
                                icon: Icon(
                                  _filtrosAbiertos
                                      ? Icons.expand_less_rounded
                                      : Icons.tune_rounded,
                                ),
                                tooltip: 'Filtros avanzados',
                              ),
                            ],
                          ),
                          AnimatedCrossFade(
                            firstChild: const SizedBox(width: double.infinity),
                            secondChild: Padding(
                              padding: const EdgeInsets.only(top: 12.0),
                              child: _modoBusqueda == 0
                                  ? _construirFiltrosCantos(usarLatina)
                                  : _construirFiltrosListas(),
                            ),
                            crossFadeState: _filtrosAbiertos
                                ? CrossFadeState.showSecond
                                : CrossFadeState.showFirst,
                            duration: const Duration(milliseconds: 220),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _modoBusqueda == 0
                                ? '${_resultadosCantos.length} cantos encontrados'
                                : '${_resultadosListas.length} listas encontradas',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colorTextoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _modoBusqueda == 0
                          ? _construirResultadosCantos(
                              colorTarjeta,
                              colorTextoPrincipal,
                              colorTextoSecundario,
                              colorPrimario,
                              usarLatina,
                            )
                          : _construirResultadosListas(
                              colorTarjeta,
                              colorTextoPrincipal,
                              colorPrimario,
                            ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  Widget _construirFiltrosCantos(bool usarLatina) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Velocidad:',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            FilterChip(
              label: const Text('Indefinido'),
              selected: _velocidadesSeleccionadas.contains(0),
              onSelected: (v) {
                setState(
                  () => v
                      ? _velocidadesSeleccionadas.add(0)
                      : _velocidadesSeleccionadas.remove(0),
                );
                _filtrarCantos();
              },
            ),
            FilterChip(
              label: const Text('Rápido'),
              selected: _velocidadesSeleccionadas.contains(1),
              onSelected: (v) {
                setState(
                  () => v
                      ? _velocidadesSeleccionadas.add(1)
                      : _velocidadesSeleccionadas.remove(1),
                );
                _filtrarCantos();
              },
            ),
            FilterChip(
              label: const Text('Lento'),
              selected: _velocidadesSeleccionadas.contains(2),
              onSelected: (v) {
                setState(
                  () => v
                      ? _velocidadesSeleccionadas.add(2)
                      : _velocidadesSeleccionadas.remove(2),
                );
                _filtrarCantos();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Tono destino: ', style: TextStyle(fontSize: 12.5)),
                DropdownButton<String?>(
                  value: _tonoDestino,
                  hint: const Text('Original'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Original'),
                    ),
                    ...AccionesCanto.tonosDisponibles.map(
                      (t) => DropdownMenuItem<String?>(
                        value: t,
                        child: Text(
                          TransportadorTonos.formatearNotacion(
                            t,
                            usarLatina: usarLatina,
                          ),
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _tonoDestino = val);
                  },
                ),
              ],
            ),
            FilterChip(
              avatar: const Icon(Icons.shuffle, size: 16),
              label: const Text('Random'),
              selected: _ordenAleatorio,
              onSelected: (v) {
                setState(() => _ordenAleatorio = v);
                _filtrarCantos();
              },
            ),
            FilterChip(
              avatar: const Icon(Icons.lyrics_outlined, size: 16),
              label: const Text('Mostrar letra'),
              selected: _mostrarLetra,
              onSelected: (v) {
                setState(() => _mostrarLetra = v);
              },
            ),
            OutlinedButton.icon(
              onPressed: _abrirSelectorEtiquetas,
              icon: const Icon(Icons.label_outline, size: 18),
              label: Text('Etiquetas (${_etiquetasSeleccionadas.length})'),
            ),
          ],
        ),
        if (_etiquetasSeleccionadas.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            children: _etiquetasSeleccionadas.map((e) {
              return Chip(
                label: Text(e, style: const TextStyle(fontSize: 11.5)),
                onDeleted: () {
                  setState(() => _etiquetasSeleccionadas.remove(e));
                  _filtrarCantos();
                },
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _construirFiltrosListas() {
    String nombreCantoSeleccionado = 'Cualquier canto';
    if (_idCantoEnListaFiltro != null) {
      final encontrado = _todosCantos
          .where((c) => c.idcantos == _idCantoEnListaFiltro)
          .firstOrNull;
      if (encontrado != null) nombreCantoSeleccionado = encontrado.titulo;
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: _abrirSelectorCantoParaLista,
          icon: const Icon(Icons.music_note, size: 18),
          label: Text(nombreCantoSeleccionado, overflow: TextOverflow.ellipsis),
        ),
        if (_idCantoEnListaFiltro != null)
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {
              setState(() => _idCantoEnListaFiltro = null);
              _filtrarListas();
            },
          ),
        OutlinedButton.icon(
          onPressed: () async {
            final elegida = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
            );
            if (elegida != null) {
              setState(() {
                _fechaListaFiltro = elegida.toIso8601String().substring(0, 10);
              });
              _filtrarListas();
            }
          },
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text(_fechaListaFiltro ?? 'Cualquier fecha'),
        ),
        if (_fechaListaFiltro != null)
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {
              setState(() => _fechaListaFiltro = null);
              _filtrarListas();
            },
          ),
      ],
    );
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

  Widget _construirLetraNativa({
    required String htmlRaw,
    required Color colorTextoBase,
    required Color colorAcorde,
    required int semitonos,
    required bool usarBemoles,
  }) {
    final double tamanoLetra = ConfiguracionApp.tamanoLetraCantoNotifier.value;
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
                      fontSize: tamanoLetra,
                      height: 1.15,
                    ),
                    children: spansArriba,
                  ),
                ),
                Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontFamily: 'JetBrainsMono',
                      fontSize: tamanoLetra,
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
                fontFamily: 'JetBrainsMono',
                fontSize: tamanoLetra,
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

  Widget _construirResultadosCantos(
    Color colorTarjeta,
    Color colorTextoPrincipal,
    Color colorTextoSecundario,
    Color colorPrimario,
    bool usarLatina,
  ) {
    if (_resultadosCantos.isEmpty) {
      return const Center(
        child: Text(
          'No se encontraron cantos con esos filtros.',
          style: TextStyle(fontFamily: 'Poppins', color: Colors.grey),
        ),
      );
    }
    return RefreshIndicator(
      color: colorPrimario,
      onRefresh: () async {
        final ok = await SincronizadorApp.sincronizarTodo(context);
        if (ok) {
          await _cargarDatosIniciales();
          _filtrarCantos();
        }
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10.0),
        itemCount: _resultadosCantos.length,
      itemBuilder: (context, index) {
        final canto = _resultadosCantos[index];
        final tonoEfectivo = _tonoDestino ?? canto.tono;
        final tonoMostrar = TransportadorTonos.formatearNotacion(
          tonoEfectivo,
          usarLatina: usarLatina,
        );
        return Card(
          color: colorTarjeta,
          margin: const EdgeInsets.only(bottom: 10.0),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            canto.titulo,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.bold,
                              fontSize: 15.0,
                              color: colorTextoPrincipal,
                            ),
                          ),
                          Text(
                            canto.autor,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.0,
                              color: colorTextoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorPrimario.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tonoMostrar,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          color: colorPrimario,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PantallaVerCanto(canto: canto),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorPrimario,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      icon: const Icon(Icons.visibility_rounded, size: 16),
                      label: const Text('Ver', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _agregandoCanto
                          ? null
                          : () => AccionesCanto.mostrarDialogoAgregarALista(
                              context: context,
                              canto: canto,
                              tonoPreseleccionado: tonoEfectivo,
                              obtenerWebController: _obtenerWebController,
                              registrarCompleter: (c) => _completerWeb = c,
                              onEstadoCarga: (v) {
                                if (mounted) {
                                  setState(() => _agregandoCanto = v);
                                }
                              },
                            ),
                      icon: const Icon(Icons.playlist_add_rounded, size: 16),
                      label: const Text(
                        '+ Lista',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PantallaCrearLista(
                              cantoInicial: canto,
                              tonoInicial: tonoEfectivo,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_circle_outline, size: 16),
                      label: const Text(
                        'Nueva lista',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                  if (_mostrarLetra) ...[
                    const Divider(height: 20),
                    _construirLetraNativa(
                      htmlRaw: canto.letra,
                      colorTextoBase: colorTextoPrincipal,
                      colorAcorde:
                          Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF7594EC)
                          : const Color(0xFF232AFD),
                      semitonos: _tonoDestino == null
                          ? 0
                          : TransportadorTonos.calcularSemitonos(
                              canto.tono,
                              _tonoDestino!,
                            ),
                      usarBemoles:
                          tonoEfectivo.contains('b') || tonoEfectivo == 'F',
                    ),
                  ],
              ],
            ),
          ),
        );
      },
      ),
    );
  }

    Widget _construirResultadosListas(
    Color colorTarjeta,
    Color colorTextoPrincipal,
    Color colorPrimario,
  ) {
    if (_resultadosListas.isEmpty) {
      return const Center(
        child: Text(
          'No se encontraron listas con esos filtros.',
          style: TextStyle(fontFamily: 'Poppins', color: Colors.grey),
        ),
      );
    }

    return Column(
      children: [
        if (_eliminando) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: RefreshIndicator(
            color: colorPrimario,
            onRefresh: () async {
              final ok = await SincronizadorApp.sincronizarTodo(context);
              if (ok) {
                await _cargarDatosIniciales();
                _filtrarListas();
              }
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(10.0),
              itemCount: _resultadosListas.length,
            itemBuilder: (context, index) {
              final lista = _resultadosListas[index];
              return Card(
                color: colorTarjeta,
                margin: const EdgeInsets.only(bottom: 10.0),
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          lista.visibilidad == 0
                              ? const Icon(
                                  Icons.lock_outline,
                                  color: Colors.orange,
                                )
                              : Icon(
                                  Icons.queue_music_rounded,
                                  color: colorPrimario,
                                ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lista.nombreLista,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.5,
                                    color: colorTextoPrincipal,
                                  ),
                                ),
                                Text(
                                  'Fecha: ${lista.fechaCulto}',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12.0,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () async {
                              final navigator = Navigator.of(context);
                              final cantos = await BaseDatosLocal.instancia
                                  .consultarCantosDeLista(lista.idlistas);
                              await navigator.push(
                                MaterialPageRoute(
                                  builder: (_) => PantallaListaCantos(
                                    lista: lista,
                                    cantos: cantos,
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: colorPrimario,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                            ),
                            icon: const Icon(
                              Icons.visibility_rounded,
                              size: 16,
                            ),
                            label: const Text(
                              'Ver',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          if (_puedeEditar) ...[
                            OutlinedButton.icon(
                              onPressed: () => _editarLista(lista),
                              icon: const Icon(Icons.edit_rounded, size: 16),
                              label: const Text(
                                'Editar',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _eliminando
                                  ? null
                                  : () => _confirmarYEliminarLista(lista),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                side: const BorderSide(color: Colors.red),
                              ),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'Eliminar',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        ),
      ],
    );
  }
}
