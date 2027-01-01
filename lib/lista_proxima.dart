import 'package:alabanza_monte_sion/clases_aux/base_datos_local.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/modelos_extra.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todas_listas.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/clases_aux/notificador_cambios_firebase.dart';
import 'package:alabanza_monte_sion/pantalla_lista_cantos.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class ListaProxima extends StatefulWidget {
  const ListaProxima({super.key});

  @override
  State<ListaProxima> createState() => ListaProximaState();
}

class ListaProximaState extends State<ListaProxima> {
  ListaAlabanza? _proximaLista;
  List<CantoServicio> _cantosDeLaLista = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    recargarDesdeLocal();
  }

  Future<void> recargarDesdeLocal() async {
    final elegida = await BaseDatosLocal.instancia.consultarProximaLista();

    NotificadorCambiosFirebase.idListaProxima = elegida?.idlistas;
    NotificadorCambiosFirebase.verificarAlertaPendiente();

    final cantosEncontrados = elegida != null
        ? await BaseDatosLocal.instancia.consultarCantosDeLista(
            elegida.idlistas,
          )
        : <CantoServicio>[];

    if (mounted) {
      setState(() {
        _proximaLista = elegida;
        _cantosDeLaLista = cantosEncontrados;
        _cargando = false;
      });
    }
  }

  Future<void> _copiarListaAlPortapapeles() async {
    if (_proximaLista == null) return;

    final bool usarLatina = ConfiguracionApp.notacionLatinaNotifier.value;
    final buffer = StringBuffer();
    buffer.writeln('"${_proximaLista!.nombreLista}"');

    for (final item in _cantosDeLaLista) {
      final tonoFormateado = TransportadorTonos.formatearNotacion(
        item.tonoTocar,
        usarLatina: usarLatina,
      );
      buffer.writeln(
        '- ${item.canto.titulo} - ${item.canto.autor} ($tonoFormateado)',
      );
    }

    await Clipboard.setData(ClipboardData(text: buffer.toString().trim()));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Lista copiada al portapapeles'),
        duration: Duration(seconds: 2),
        backgroundColor: Colors.green,
      ),
    );
  }

  Future<void> _abrirPantallaDeCantos() async {
    if (_proximaLista == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PantallaListaCantos(
          lista: _proximaLista!,
          cantos: _cantosDeLaLista,
        ),
      ),
    );

    recargarDesdeLocal();
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;

    final Color colorFondoTarjeta =
        esOscuro ? const Color(0xFF1E1E1E) : Colors.grey[300]!;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario =
        esOscuro ? Colors.white70 : Colors.black54;
    final Color colorDivisor = esOscuro ? Colors.white12 : Colors.black12;
    final Color colorCirculoNumero =
        esOscuro ? colorPrimario : Colors.black87;
    final Color colorFondoBadgeTono =
        esOscuro ? const Color(0xFF2C2C2C) : Colors.white;
    final Color colorBordeBadgeTono =
        esOscuro ? Colors.white24 : Colors.black26;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 4.0),
      child: Material(
        color: colorFondoTarjeta,
        borderRadius: BorderRadius.circular(10.0),
        child: InkWell(
          borderRadius: BorderRadius.circular(10.0),
          onTap: _proximaLista == null ? null : _abrirPantallaDeCantos,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10.0),
              border: esOscuro
                  ? Border.all(color: Colors.white12)
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Próxima lista',
                      style: TextStyle(
                        color: colorTextoPrincipal,
                        fontSize: 16.0,
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (_proximaLista != null)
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
                          _proximaLista!.nombreLista,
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
                if (_cargando)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12.0),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                  )
                else if (_proximaLista == null)
                  Text(
                    'No hay una lista próxima programada.',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      color: colorTextoSecundario,
                    ),
                  )
                else ...[
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _cantosDeLaLista.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 8.0,
                      thickness: 0.6,
                      color: colorDivisor,
                    ),
                    itemBuilder: (context, index) {
                      final item = _cantosDeLaLista[index];
                      final canto = item.canto;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.0),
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
                                color: colorFondoBadgeTono,
borderRadius: BorderRadius.circular(5.0),
                                border: Border.all(color: colorBordeBadgeTono),
                              ),
                              child: ValueListenableBuilder(
                                valueListenable:
                                    ConfiguracionApp.notacionLatinaNotifier,
                                builder: (context, usarLatina, _) {
                                  final tonoFormateado =
                                      TransportadorTonos.formatearNotacion(
                                        item.tonoTocar,
                                        usarLatina: usarLatina,
                                      );
                                  return Text(
                                    tonoFormateado,
                                    style: TextStyle(
                                      color: colorTextoPrincipal,
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11.5,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10.0),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _copiarListaAlPortapapeles,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorTextoPrincipal,
                        backgroundColor: colorFondoBadgeTono,
                        side: BorderSide(color: colorBordeBadgeTono),
                        padding: const EdgeInsets.symmetric(vertical: 8.0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.0),
                        ),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text(
                        'Copiar lista',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 13.0,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
