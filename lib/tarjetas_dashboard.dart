import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:material_ui/material_ui.dart';

class TarjetasDashboard extends StatefulWidget {
  final VoidCallback onAbrirBusqueda;
  final VoidCallback onAbrirCrearLista;
  final VoidCallback onAbrirCantos;
  final VoidCallback onAbrirTodasListas;

  const TarjetasDashboard({
    super.key,
    required this.onAbrirBusqueda,
    required this.onAbrirCrearLista,
    required this.onAbrirCantos,
    required this.onAbrirTodasListas,
  });

  @override
  State<TarjetasDashboard> createState() => _TarjetasDashboardState();
}

class _TarjetasDashboardState extends State<TarjetasDashboard> {
  bool _puedeCrearListas = false;

  @override
  void initState() {
    super.initState();
    _verificarPermisos();
    SesionUsuario.usuarioNotifier.addListener(_verificarPermisos);
  }

  @override
  void dispose() {
    SesionUsuario.usuarioNotifier.removeListener(_verificarPermisos);
    super.dispose();
  }

  Future<void> _verificarPermisos() async {
    final permiso = await SesionUsuario.puedeEditar();
    if (mounted) {
      setState(() => _puedeCrearListas = permiso);
    }
  }

  Widget _construirCard({
    required BuildContext context,
    required IconData icono,
    required String titulo,
    required String descripcion,
    required Color colorAcento,
    required VoidCallback onTap,
  }) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorTarjeta = esOscuro
        ? const Color(0xFF1E1E1E)
        : Colors.white;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario = esOscuro
        ? Colors.white70
        : Colors.black54;

    return Material(
      color: colorTarjeta,
      borderRadius: BorderRadius.circular(12.0),
      elevation: esOscuro ? 2 : 3,
      shadowColor: Colors.black.withValues(alpha: 0.15),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.0),
            border: Border.all(
              color: esOscuro ? Colors.white12 : Colors.black12,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10.0),
                decoration: BoxDecoration(
                  color: colorAcento.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: Icon(icono, color: colorAcento, size: 28.0),
              ),
              const SizedBox(height: 12.0),
              Text(
                titulo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  color: colorTextoPrincipal,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6.0),
              Expanded(
                child: Text(
                  descripcion,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11.5,
                    color: colorTextoSecundario,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color azulPrimario = ConfiguracionApp.colorAcentoNotifier.value;

    final List<Widget> tarjetas = [
      _construirCard(
        context: context,
        icono: Icons.search_rounded,
        titulo: 'Búsqueda',
        descripcion:
            'Busca cantos en específico o listas ya creadas mediante filtros.',
        colorAcento: azulPrimario,
        onTap: widget.onAbrirBusqueda,
      ),
      if (_puedeCrearListas)
        _construirCard(
          context: context,
          icono: Icons.playlist_add_rounded,
          titulo: 'Crear Lista para Servicio',
          descripcion: 'Arma una nueva lista con fecha, cantos, tonos y orden.',
          colorAcento: Colors.green[600]!,
          onTap: widget.onAbrirCrearLista,
        ),
      _construirCard(
        context: context,
        icono: Icons.library_music_rounded,
        titulo: 'Cantos',
        descripcion: 'Todos los cantos registrados en orden alfabético.',
        colorAcento: Colors.deepPurple[400]!,
        onTap: widget.onAbrirCantos,
      ),
      _construirCard(
        context: context,
        icono: Icons.history_rounded,
        titulo: 'Lista de Todos los Servicios',
        descripcion:
            'Historial de todas las listas creadas de forma descendente.',
        colorAcento: Colors.orange[700]!,
        onTap: widget.onAbrirTodasListas,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 8.0),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        crossAxisSpacing: 10.0,
        mainAxisSpacing: 10.0,
        childAspectRatio: 0.88,
        children: tarjetas,
      ),
    );
  }
}
