import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/transportador_tonos.dart';
import 'package:alabanza_monte_sion/pantalla_cuenta.dart';
import 'package:alabanza_monte_sion/pantalla_login.dart';
import 'package:material_ui/material_ui.dart';

class PantallaConfiguracion extends StatefulWidget {
  const PantallaConfiguracion({super.key});

  @override
  State<PantallaConfiguracion> createState() => _PantallaConfiguracionState();
}

class _PantallaConfiguracionState extends State<PantallaConfiguracion> {
  String? _usuarioLogueado;

  @override
  void initState() {
    super.initState();
    _cargarSesion();
    SesionUsuario.usuarioNotifier.addListener(_cargarSesion);
  }

  Future<void> _cargarSesion() async {
    final user = await SesionUsuario.obtenerUsuarioActual();
    if (mounted) {
      setState(() => _usuarioLogueado = user);
    }
  }

  @override
  void dispose() {
    SesionUsuario.usuarioNotifier.removeListener(_cargarSesion);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorIconoDrawer = esOscuro ? Colors.white : Colors.black87;
    final Color colorFondoPantalla = esOscuro ? const Color(0xFF121212) : const Color(0xFFF4F6F9);
    final Color colorTarjeta = esOscuro ? const Color(0xFF1E1E1E) : Colors.white;
    final Color colorTextoPrincipal = esOscuro ? Colors.white : Colors.black;
    final Color colorTextoSecundario = esOscuro ? Colors.white70 : Colors.black54;
    final Color colorAcorde = esOscuro ? const Color(0xFF7594EC) : const Color(0xFF232AFD);

    return ValueListenableBuilder<Color>(
      valueListenable: ConfiguracionApp.colorAcentoNotifier,
      builder: (context, colorPrimario, _) {
        return Scaffold(
          backgroundColor: colorFondoPantalla,
          appBar: AppBar(
            backgroundColor: colorPrimario,
            iconTheme: const IconThemeData(color: Colors.white),
            title: const Text(
              'Configuración',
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
                      ListTile(
                        leading: Icon(Icons.home, color: colorIconoDrawer),
                        title: const Text('Inicio'),
                        onTap: () {
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        },
                      ),
                      if (_usuarioLogueado != null)
                        ListTile(
                          leading: Icon(Icons.person, color: colorIconoDrawer),
                          title: const Text('Cuenta'),
                          onTap: () {
                            Navigator.pop(context);
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PantallaCuenta(),
                              ),
                            );
                          },
                        ),
                      ListTile(
                        leading: Icon(Icons.settings, color: colorIconoDrawer),
                        title: const Text('Configuración'),
                        selected: true,
                        onTap: () {
                          Navigator.pop(context);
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
                          leading: Icon(Icons.login, color: colorPrimario),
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
                            await navigator.push(
                              MaterialPageRoute(
                                builder: (_) => const PantallaLogin(),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(14.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. SECCIÓN DE TEMA
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: colorTarjeta,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.palette_outlined, color: colorPrimario),
                          const SizedBox(width: 8.0),
                          Text(
                            'Tema de la aplicación',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.bold,
                              fontSize: 16.0,
                              color: colorTextoPrincipal,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12.0),
                      ValueListenableBuilder<ThemeMode>(
                        valueListenable: ConfiguracionApp.temaNotifier,
                        builder: (context, modoActual, _) {
                          return SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text('Sistema', style: TextStyle(fontSize: 12)),
                                icon: Icon(Icons.brightness_auto, size: 18),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Claro', style: TextStyle(fontSize: 12)),
                                icon: Icon(Icons.light_mode, size: 18),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Oscuro', style: TextStyle(fontSize: 12)),
                                icon: Icon(Icons.dark_mode, size: 18),
                              ),
                            ],
                            selected: {modoActual},
                            onSelectionChanged: (Set<ThemeMode> seleccion) {
                              ConfiguracionApp.cambiarTema(seleccion.first);
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 16.0),
                      Text(
                        'Color principal',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: colorTextoPrincipal,
                        ),
                      ),
                      const SizedBox(height: 10.0),
                      ValueListenableBuilder<String>(
                        valueListenable: ConfiguracionApp.colorAcentoKeyNotifier,
                        builder: (context, claveActual, _) {
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: ConfiguracionApp
                                .coloresAcentoDisponibles
                                .entries
                                .map((entry) {
                              final bool seleccionado = entry.key == claveActual;
                              final String etiqueta =
                                  ConfiguracionApp.nombresColoresAcento[entry.key] ??
                                      '';
                              return GestureDetector(
                                onTap: () =>
                                    ConfiguracionApp.cambiarColorAcento(entry.key),
                                child: Column(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 200),
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: entry.value,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: seleccionado
                                              ? (esOscuro
                                                  ? Colors.white
                                                  : Colors.black87)
                                              : Colors.transparent,
                                          width: 3.0,
                                        ),
                                        boxShadow: seleccionado
                                            ? [
                                                BoxShadow(
                                                  color: entry.value
                                                      .withValues(alpha: 0.45),
                                                  blurRadius: 8,
                                                ),
                                              ]
                                            : null,
                                      ),
                                      child: seleccionado
                                          ? const Icon(
                                              Icons.check_rounded,
                                              color: Colors.white,
                                              size: 20,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(height: 4.0),
                                    Text(
                                      etiqueta,
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 11.0,
                                        fontWeight: seleccionado
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: seleccionado
                                            ? colorTextoPrincipal
                                            : colorTextoSecundario,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14.0),

                // 2. TAMAÑO DE TODA LA INTERFAZ (ESCALA GLOBAL)
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: colorTarjeta,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: ValueListenableBuilder(
                    valueListenable: ConfiguracionApp.escalaInterfazNotifier,
                    builder: (context, escalaActual, _) {
                      final porcentaje = (escalaActual * 100).round();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.aspect_ratio_rounded,
                                    color: colorPrimario,
                                  ),
                                  const SizedBox(width: 8.0),
                                  Text(
                                    'Tamaño de la interfaz',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15.5,
                                      color: colorTextoPrincipal,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '$porcentaje%',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                  color: colorPrimario,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4.0),
                          Text(
                            'Ajusta el tamaño de menús, botones y listas',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12.0,
                              color: colorTextoSecundario,
                            ),
                          ),
                          Slider(
                            value: escalaActual,
                            min: 0.85,
                            max: 1.35,
                            divisions: 10,
                            activeColor: colorPrimario,
                            label: '$porcentaje%',
                            onChanged: (valor) {
                              ConfiguracionApp.cambiarEscalaInterfaz(valor);
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14.0),
                // 3. TAMAÑO EXCLUSIVO DE LETRA Y ACORDES DE LOS CANTOS
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: colorTarjeta,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: ValueListenableBuilder(
                    valueListenable: ConfiguracionApp.tamanoLetraCantoNotifier,
                    builder: (context, tamanoCanto, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.format_size,
                                    color: colorPrimario,
                                  ),
                                  const SizedBox(width: 8.0),
                                  Text(
                                    'Letra y acordes (Cantos)',
                                    style: TextStyle(
                                      fontFamily: 'Poppins',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15.5,
                                      color: colorTextoPrincipal,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${tamanoCanto.toStringAsFixed(1)} pt',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.bold,
                                  color: colorPrimario,
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: tamanoCanto,
                            min: 10.0,
                            max: 24.0,
                            divisions: 14,
                            activeColor: colorPrimario,
                            label: '${tamanoCanto.toStringAsFixed(1)} pt',
                            onChanged: (valor) {
                              ConfiguracionApp.cambiarTamanoLetraCanto(valor);
                            },
                          ),
                          // Vista previa en vivo (también refleja si está en notación latina)
                          ValueListenableBuilder(
                            valueListenable:
                                ConfiguracionApp.notacionLatinaNotifier,
                            builder: (context, usarLatina, _) {
                              final acorde1 = TransportadorTonos.formatearNotacion(
                                'D',
                                usarLatina: usarLatina,
                              );
                              final acorde2 = TransportadorTonos.formatearNotacion(
                                'A',
                                usarLatina: usarLatina,
                              );
                              final acorde3 = TransportadorTonos.formatearNotacion(
                                'Bm7',
                                usarLatina: usarLatina,
                              );
                              return Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12.0),
                                decoration: BoxDecoration(
                                  color: esOscuro
                                      ? const Color(0xFF121212)
                                      : const Color(0xFFF4F6F9),
                                  borderRadius: BorderRadius.circular(8.0),
                                  border: Border.all(
                                    color: esOscuro
                                        ? Colors.white12
                                        : Colors.black12,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$acorde1            $acorde2        $acorde3',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: tamanoCanto,
                                        fontWeight: FontWeight.bold,
                                        color: colorAcorde,
                                      ),
                                    ),
                                    Text(
                                      'Alabanza Monte Sión en vivo',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: tamanoCanto,
                                        color: colorTextoPrincipal,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14.0),
                // 4. OPCIONES EXTRA EN VIVO
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  decoration: BoxDecoration(
                    color: colorTarjeta,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: Column(
                    children: [
                      ValueListenableBuilder<bool>(
                        valueListenable: ConfiguracionApp.soloLetraNotifier,
                        builder: (context, soloLetra, _) {
                          return SwitchListTile(
                            secondary: Icon(
                              Icons.music_off_rounded,
                              color: colorPrimario,
                            ),
                            title: Text(
                              'Modo solo letra',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                                color: colorTextoPrincipal,
                              ),
                            ),
                            subtitle: Text(
                              'Oculta los acordes y controles de tono en las listas',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.0,
                                color: colorTextoSecundario,
                              ),
                            ),
                            value: soloLetra,
                            activeTrackColor: colorPrimario,
                            onChanged: (valor) {
                              ConfiguracionApp.cambiarSoloLetra(valor);
                            },
                          );
                        },
                      ),
                      Divider(
                        height: 1,
                        color: esOscuro ? Colors.white12 : Colors.black12,
                      ),
                      ValueListenableBuilder(
                        valueListenable: ConfiguracionApp.pantallaActivaNotifier,
                        builder: (context, activa, _) {
                          return SwitchListTile(
                            secondary: Icon(
                              Icons.screen_lock_portrait,
                              color: colorPrimario,
                            ),
                            title: Text(
                              'Mantener pantalla encendida',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                                color: colorTextoPrincipal,
                              ),
                            ),
                            subtitle: Text(
                              'Evita que se bloquee mientras tocas un canto',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.0,
                                color: colorTextoSecundario,
                              ),
                            ),
                            value: activa,
                            activeTrackColor: colorPrimario,
                            onChanged: (val) {
                              ConfiguracionApp.cambiarPantallaActiva(val);
                            },
                          );
                        },
                      ),
                      Divider(
                        height: 1,
                        color: esOscuro ? Colors.white12 : Colors.black12,
                      ),
                      ValueListenableBuilder(
                        valueListenable: ConfiguracionApp.notacionLatinaNotifier,
                        builder: (context, latina, _) {
                          return SwitchListTile(
                            secondary: Icon(
                              Icons.music_note_rounded,
                              color: colorPrimario,
                            ),
                            title: Text(
                              'Notación de acordes latina',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w600,
                                fontSize: 14.5,
                                color: colorTextoPrincipal,
                              ),
                            ),
                            subtitle: Text(
                              latina
                                  ? 'Activada: Do, Re, Mi, Fa, Sol, La, Si'
                                  : 'Desactivada: C, D, E, F, G, A, B',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12.0,
                                color: colorTextoSecundario,
                              ),
                            ),
                            value: latina,
                            activeTrackColor: colorPrimario,
                            onChanged: (val) {
                              ConfiguracionApp.cambiarNotacionLatina(val);
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
