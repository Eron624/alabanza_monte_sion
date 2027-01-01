import 'dart:async';
import 'dart:convert';
import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todas_listas.dart';
import 'package:alabanza_monte_sion/clases_aux/modelos_extra.dart';
import 'package:alabanza_monte_sion/clases_aux/sincronizador_app.dart';
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

class PantallaCrearLista extends StatefulWidget {
  final Canto? cantoInicial;
  final String? tonoInicial;
  final ListaAlabanza? listaEditar;
  final List<CantoServicio>? cantosEditar;

  const PantallaCrearLista({
    super.key,
    this.cantoInicial,
    this.tonoInicial,
    this.listaEditar,
    this.cantosEditar,
  });

  @override
  State<PantallaCrearLista> createState() => _PantallaCrearListaState();
}

class _PantallaCrearListaState extends State<PantallaCrearLista> {
  final _nombreCtrl = TextEditingController();
  DateTime _fechaSeleccionada = DateTime.now();
  int _visibilidad = 1; // 1 = Pública, 0 = Privada
  bool _guardando = false;

  // Lista de cantos seleccionados junto con su tonoTocar
  final List<({Canto canto, String tonoTocar})> _cantosSeleccionados = [];

  static const List<String> _tonosDisponibles = [
    'C', 'C#', 'Db', 'D', 'D#', 'Eb', 'E', 'F', 'F#', 'Gb', 'G', 'G#', 'Ab', 'A', 'A#', 'Bb', 'B',
    'Cm', 'C#m', 'Dm', 'D#m', 'Ebm', 'Em', 'Fm', 'F#m', 'Gm', 'G#m', 'Am', 'A#m', 'Bbm', 'Bm',
  ];

  Completer<String>? _completerWeb;
  WebViewController? _webController;
  bool get _esEdicion => widget.listaEditar != null;

  @override
  void initState() {
    super.initState();
    if (_esEdicion) {
      _nombreCtrl.text = widget.listaEditar!.nombreLista;
      _fechaSeleccionada =
          DateTime.tryParse(widget.listaEditar!.fechaCulto) ?? DateTime.now();
      _visibilidad = widget.listaEditar!.visibilidad;
      if (widget.cantosEditar != null) {
        for (final item in widget.cantosEditar!) {
          _cantosSeleccionados.add((
            canto: item.canto,
            tonoTocar: item.tonoTocar,
          ));
        }
      }
    } else if (widget.cantoInicial != null) {
      _cantosSeleccionados.add((
        canto: widget.cantoInicial!,
        tonoTocar: widget.tonoInicial ?? widget.cantoInicial!.tono,
      ));
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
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

  Future<void> _seleccionarFecha() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (elegida != null) {
      setState(() => _fechaSeleccionada = elegida);
    }
  }

  Future<void> _abrirSelectorDeCantos() async {
    final todos = await BaseDatosLocal.instancia.consultarTodosLosCantos();
    if (!mounted) return;

    String filtro = '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtrados = todos.where((c) {
              final q = filtro.toLowerCase();
              return c.titulo.toLowerCase().contains(q) ||
                  c.autor.toLowerCase().contains(q);
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.75,
              maxChildSize: 0.92,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.all(14.0),
                  child: Column(
                    children: [
                      const Text(
                        'Agregar canto a la lista',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Buscar por título o autor...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: (val) => setModalState(() => filtro = val),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollCtrl,
                          itemCount: filtrados.length,
                          itemBuilder: (_, idx) {
                            final c = filtrados[idx];
                            final yaEsta = _cantosSeleccionados
                                .any((item) => item.canto.idcantos == c.idcantos);
                            return ListTile(
                              title: Text(
                                c.titulo,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(c.autor),
                              trailing: yaEsta
                                  ? const Icon(Icons.check_circle, color: Colors.green)
                                  : const Icon(Icons.add_circle_outline),
                              onTap: () {
                                setState(() {
                                  _cantosSeleccionados
                                      .add((canto: c, tonoTocar: c.tono));
                                });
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

    Future<void> _guardarNuevaLista() async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final puedeEditar = await SesionUsuario.puedeEditar();
    if (!puedeEditar) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Inicia sesión con una cuenta de editor para guardar listas',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Escribe un título para la lista'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_cantosSeleccionados.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Agrega al menos un canto a la lista'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final usuario = await SesionUsuario.obtenerUsuarioActual();
    if (usuario == null) return;

    setState(() => _guardando = true);

    try {
      final fechaStr = _fechaSeleccionada.toIso8601String().substring(0, 10);
      final cantosPayload = _cantosSeleccionados
          .map(
            (item) => {
              'idcantos': item.canto.idcantos,
              'tonoTocar': item.tonoTocar,
            },
          )
          .toList();

      // Si estamos editando una lista que aún es solo local (ID negativo), guardamos directo en SQLite
      if (_esEdicion && widget.listaEditar!.idlistas < 0) {
        await BaseDatosLocal.instancia.editarListaLocal(
          idlistas: widget.listaEditar!.idlistas,
          nombreLista: nombre,
          fechaCulto: fechaStr,
          visibilidad: _visibilidad,
          cantosConTono: cantosPayload,
        );

        messenger.showSnackBar(
          const SnackBar(
            content: Text('Lista local actualizada correctamente'),
            backgroundColor: Colors.green,
          ),
        );
        navigator.pop(true);
        return;
      }

      if (!await SincronizadorApp.hayConexionInternet()) {
        throw Exception('Sin conexión a internet');
      }

      final ctrl = _obtenerWebController();
      try {
        await ctrl.runJavaScript('document.body.innerText = "";');
      } catch (_) {}

      _completerWeb = Completer<String>();

      final Map<String, String> params = {
        'accion': _esEdicion ? 'editar' : 'crear',
        'nombreLista': nombre,
        'fechaCulto': fechaStr,
        'usuario': usuario,
        'visibilidad': _visibilidad.toString(),
        'cantos': jsonEncode(cantosPayload),
        'i': '1',
      };

      if (_esEdicion) {
        params['idlistas'] = widget.listaEditar!.idlistas.toString();
      }

      final uri = Uri.https(
        'alabanzamontesion.gt.tc',
        '/alabanza/includes/php/api_guardar_lista.php',
        params,
      );

      await ctrl.loadRequest(uri);
      final respStr = await _completerWeb!.future.timeout(
        const Duration(seconds: 20),
      );
      final respJson = json.decode(respStr);

      if (respJson['success'] == true) {
        if (_esEdicion) {
          await BaseDatosLocal.instancia.editarListaLocal(
            idlistas: widget.listaEditar!.idlistas,
            nombreLista: nombre,
            fechaCulto: fechaStr,
            visibilidad: _visibilidad,
            cantosConTono: cantosPayload,
          );
        } else {
          final int nuevoIdLista = int.parse(respJson['idlistas'].toString());
          await BaseDatosLocal.instancia.guardarNuevaListaLocal(
            idlistas: nuevoIdLista,
            nombreLista: nombre,
            fechaCulto: fechaStr,
            usuario: usuario,
            visibilidad: _visibilidad,
            cantosConTono: cantosPayload,
          );
        }

        await NotificadorCambiosFirebase.notificarCambioLista(
          idlistas: _esEdicion
              ? widget.listaEditar!.idlistas
              : int.parse(respJson['idlistas'].toString()),
          nombreLista: nombre,
          tipoCambio: _esEdicion ? 'edicion' : 'nueva',
        );

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              _esEdicion
                  ? 'Lista actualizada correctamente'
                  : 'Lista creada y guardada correctamente',
            ),
            backgroundColor: Colors.green,
          ),
        );
        navigator.pop(true);
      } else {
        throw Exception(
          respJson['message'] ??
              (_esEdicion
                  ? 'Error al actualizar la lista'
                  : 'Error al crear la lista'),
        );
      }
    } catch (e) {
      if (!mounted) return;

      final bool? guardarLocal = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sin conexión al servidor'),
          content: Text(
            _esEdicion
                ? 'No se pudo conectar con la base de datos. ¿Deseas guardar los cambios localmente en este dispositivo?'
                : 'No se pudo conectar con la base de datos. ¿Deseas guardar esta lista localmente en tu dispositivo para subirla después?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Guardar localmente'),
            ),
          ],
        ),
      );

      if (guardarLocal == true) {
        final fechaStr = _fechaSeleccionada.toIso8601String().substring(0, 10);
        final cantosPayload = _cantosSeleccionados
            .map(
              (item) => {
                'idcantos': item.canto.idcantos,
                'tonoTocar': item.tonoTocar,
              },
            )
            .toList();

        if (_esEdicion) {
          await BaseDatosLocal.instancia.editarListaLocal(
            idlistas: widget.listaEditar!.idlistas,
            nombreLista: nombre,
            fechaCulto: fechaStr,
            visibilidad: _visibilidad,
            cantosConTono: cantosPayload,
          );
        } else {
          await BaseDatosLocal.instancia.guardarListaLocalOffline(
            nombreLista: nombre,
            fechaCulto: fechaStr,
            visibilidad: _visibilidad,
            usuario: usuario,
            cantosSeleccionados: cantosPayload,
          );
        }

        messenger.showSnackBar(
          SnackBar(
            content: Text(
              _esEdicion
                  ? 'Cambios guardados localmente'
                  : 'Lista guardada localmente (pendiente de subir)',
            ),
            backgroundColor: Colors.orange,
          ),
        );
        navigator.pop(true);
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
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
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;
    final fechaFormateada = _fechaSeleccionada.toIso8601String().substring(
      0,
      10,
    );
    return Scaffold(
      backgroundColor: colorFondo,
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Crear Lista para Servicio',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'Poppins',
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(12.0),
          color: colorTarjeta,
          child: ElevatedButton.icon(
            onPressed: _guardando ? null : _guardarNuevaLista,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[700],
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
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
              _guardando ? 'Guardando lista...' : 'Guardar Lista',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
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
          SingleChildScrollView(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Datos principales de la lista
                Container(
                  padding: const EdgeInsets.all(14.0),
                  decoration: BoxDecoration(
                    color: colorTarjeta,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _nombreCtrl,
                        decoration: InputDecoration(
                          labelText: 'Título de la lista (ej. Culto Dominical)',
                          prefixIcon: const Icon(Icons.title),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _seleccionarFecha,
                              icon: const Icon(Icons.calendar_today, size: 18),
                              label: Text('Fecha: $fechaFormateada'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          DropdownButton(
                            value: _visibilidad,
                            items: const [
                              DropdownMenuItem(
                                value: 1,
                                child: Text('Pública'),
                              ),
                              DropdownMenuItem(
                                value: 0,
                                child: Text('Privada'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _visibilidad = val);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Botón para agregar más cantos
                OutlinedButton.icon(
                  onPressed: _abrirSelectorDeCantos,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: colorPrimario),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.add, color: colorPrimario),
                  label: const Text(
                    'Agregar canto',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                      color: colorPrimario,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Lista reordenable de cantos agregados
                if (_cantosSeleccionados.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24.0),
                    child: Center(
                      child: Text(
                        'Aún no has agregado cantos a esta lista.',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  )
                else
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _cantosSeleccionados.length,
                    // ignore: deprecated_member_use
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _cantosSeleccionados.removeAt(oldIndex);
                        _cantosSeleccionados.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final item = _cantosSeleccionados[index];
                      final listaTonos = List.from(_tonosDisponibles);
                      if (!listaTonos.contains(item.tonoTocar)) {
                        listaTonos.insert(0, item.tonoTocar);
                      }
                      return Card(
                        key: ValueKey('${item.canto.idcantos}_$index'),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: const Icon(Icons.drag_handle),
                          title: Text(
                            '${index + 1}. ${item.canto.titulo}',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(item.canto.autor),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DropdownButton(
                                value: item.tonoTocar,
                                items: listaTonos.map((t) {
                                  return DropdownMenuItem(
                                    value: t,
                                    child: Text(
                                      TransportadorTonos.formatearNotacion(
                                        t,
                                        usarLatina: usarLatina,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (nuevoTono) {
                                  if (nuevoTono != null) {
                                    setState(() {
                                      _cantosSeleccionados[index] = (canto: item.canto, tonoTocar: nuevoTono.toString(),);
                                    });
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.red,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _cantosSeleccionados.removeAt(index);
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
