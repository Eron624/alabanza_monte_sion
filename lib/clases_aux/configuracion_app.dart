import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class ConfiguracionApp {
  static const String _keyTema = 'config_tema_modo';
  static const String _keyEscalaInterfaz = 'config_escala_interfaz';
  static const String _keyTamanoLetraCanto = 'config_tamano_letra_canto';
  static const String _keyPantallaActiva = 'config_pantalla_activa';
  static const String _keyNotacionLatina = 'config_notacion_latina';
  static const String _keySoloLetra = 'config_solo_letra';
  static const String _keyColorAcento = 'config_color_acento';

  static const Map<String, Color> coloresAcentoDisponibles = {
    'azul': Color.fromARGB(255, 55, 85, 255),
    'verde': Color(0xFF15803D),
    'morado': Color(0xFF6D28D9),
    'ambar': Color.fromARGB(255, 170, 124, 38),
    'rojo': Color(0xFFB91C1C),
  };

  static const Map<String, String> nombresColoresAcento = {
    'azul': 'Azul',
    'verde': 'Verde',
    'morado': 'Morado',
    'ambar': 'Ámbar',
    'rojo': 'Rojo',
  };

  static final ValueNotifier<ThemeMode> temaNotifier = ValueNotifier<ThemeMode>(
    ThemeMode.system,
  );
  // 1. Escala global para toda la interfaz (1.0 = normal)
  static final ValueNotifier<double> escalaInterfazNotifier =
      ValueNotifier<double>(1.0);
  // 2. Tamaño exclusivo para la letra y acordes en PantallaListaCantos
  static final ValueNotifier<double> tamanoLetraCantoNotifier =
      ValueNotifier<double>(13.5);
  static final ValueNotifier<bool> pantallaActivaNotifier = ValueNotifier<bool>(
    true,
  );
  static final ValueNotifier<bool> notacionLatinaNotifier = ValueNotifier<bool>(
    false,
  );
  static final ValueNotifier<bool> soloLetraNotifier = ValueNotifier<bool>(
    false,
  );
  static final ValueNotifier<String> colorAcentoKeyNotifier =
    ValueNotifier<String>('azul');

  static final ValueNotifier<Color> colorAcentoNotifier =
    ValueNotifier<Color>(coloresAcentoDisponibles['azul']!);


  static Future<void> inicializar() async {
    final prefs = await SharedPreferences.getInstance();

    final temaGuardado = prefs.getString(_keyTema) ?? 'system';
    if (temaGuardado == 'light') {
      temaNotifier.value = ThemeMode.light;
    } else if (temaGuardado == 'dark') {
      temaNotifier.value = ThemeMode.dark;
    } else {
      temaNotifier.value = ThemeMode.system;
    }

    escalaInterfazNotifier.value = prefs.getDouble(_keyEscalaInterfaz) ?? 1.0;
    tamanoLetraCantoNotifier.value =
        prefs.getDouble(_keyTamanoLetraCanto) ?? 13.5;
    pantallaActivaNotifier.value = prefs.getBool(_keyPantallaActiva) ?? true;
    notacionLatinaNotifier.value = prefs.getBool(_keyNotacionLatina) ?? false;
    soloLetraNotifier.value = prefs.getBool(_keySoloLetra) ?? false;
    final claveColor = prefs.getString(_keyColorAcento) ?? 'azul';
    if (coloresAcentoDisponibles.containsKey(claveColor)) {
      colorAcentoKeyNotifier.value = claveColor;
      colorAcentoNotifier.value = coloresAcentoDisponibles[claveColor]!;
    }

    if (pantallaActivaNotifier.value) {
      await WakelockPlus.enable();
    }
  }

  static Future<void> cambiarTema(ThemeMode nuevoTema) async {
    final prefs = await SharedPreferences.getInstance();
    String valor = 'system';
    if (nuevoTema == ThemeMode.light) valor = 'light';
    if (nuevoTema == ThemeMode.dark) valor = 'dark';
    await prefs.setString(_keyTema, valor);
    temaNotifier.value = nuevoTema;
  }

  static Future<void> cambiarEscalaInterfaz(double nuevaEscala) async {
    final prefs = await SharedPreferences.getInstance();
    final clamped = nuevaEscala.clamp(0.85, 1.35);
    await prefs.setDouble(_keyEscalaInterfaz, clamped);
    escalaInterfazNotifier.value = clamped;
  }

  static Future<void> cambiarTamanoLetraCanto(double nuevoTamano) async {
    final prefs = await SharedPreferences.getInstance();
    final clamped = nuevoTamano.clamp(10.0, 24.0);
    await prefs.setDouble(_keyTamanoLetraCanto, clamped);
    tamanoLetraCantoNotifier.value = clamped;
  }

  static Future<void> cambiarPantallaActiva(bool activa) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyPantallaActiva, activa);
    pantallaActivaNotifier.value = activa;

    if (activa) {
      await WakelockPlus.enable();
    } else {
      await WakelockPlus.disable();
    }
  }

  static Future<void> cambiarNotacionLatina(bool latina) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyNotacionLatina, latina);
    notacionLatinaNotifier.value = latina;
  }

  static Future<void> cambiarSoloLetra(bool soloLetra) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySoloLetra, soloLetra);
    soloLetraNotifier.value = soloLetra;
  }

  static Future<void> cambiarColorAcento(String nuevaClave) async {
    final color = coloresAcentoDisponibles[nuevaClave];
    if (color == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyColorAcento, nuevaClave);
    colorAcentoKeyNotifier.value = nuevaClave;
    colorAcentoNotifier.value = color;
  }
}
