import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/modelos_extra.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todas_listas.dart';
import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';
import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class BaseDatosLocal {
  static final BaseDatosLocal instancia = BaseDatosLocal._init();
  static Database? _database;

  BaseDatosLocal._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('alabanza_monte_sion_v2.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 1, onCreate: _crearTablas);
  }

  Future<void> _crearTablas(Database db, int version) async {
    await db.execute('''
      CREATE TABLE cantos (
        idcantos INTEGER PRIMARY KEY,
        titulo TEXT NOT NULL,
        autor TEXT NOT NULL,
        letra TEXT NOT NULL,
        tono TEXT NOT NULL,
        velocidad INTEGER NOT NULL,
        etiquetas TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE etiquetas (
        idetiquetas INTEGER PRIMARY KEY,
        etiqueta TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE listas (
        idlistas INTEGER PRIMARY KEY,
        nombreLista TEXT NOT NULL,
        fechaCulto TEXT NOT NULL,
        usuario TEXT NOT NULL,
        visibilidad INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE servicios (
        idservicios INTEGER PRIMARY KEY,
        idlistas INTEGER NOT NULL,
        idcantos INTEGER NOT NULL,
        tonoTocar TEXT NOT NULL,
        orden INTEGER NOT NULL
      )
    ''');
  }

  // ==========================================
  // GUARDAR LAS 4 TABLAS DESDE SUS APIs
  // ==========================================

  Future<int> guardarCantosDesdeApi(String jsonBody) async {
    final Map<String, dynamic> res = json.decode(jsonBody);
    final List<dynamic> data = res['data'] ?? [];
    final db = await database;
    final batch = db.batch();
    batch.delete('cantos');

    for (final item in data) {
      final canto = Canto.fromJson(item);
      batch.insert('cantos', {
        'idcantos': canto.idcantos,
        'titulo': canto.titulo,
        'autor': canto.autor,
        'letra': canto.letra,
        'tono': canto.tono,
        'velocidad': canto.velocidad,
        'etiquetas': jsonEncode(canto.etiquetas),
      });
    }
    await batch.commit(noResult: true);
    return data.length;
  }

  Future<int> guardarEtiquetasDesdeApi(String jsonBody) async {
    final Map<String, dynamic> res = json.decode(jsonBody);
    final List<dynamic> data = res['data'] ?? [];
    final db = await database;
    final batch = db.batch();
    batch.delete('etiquetas');

    for (final item in data) {
      final et = Etiqueta.fromJson(item);
      batch.insert('etiquetas', {
        'idetiquetas': et.idetiquetas,
        'etiqueta': et.etiqueta,
      });
    }
    await batch.commit(noResult: true);
    return data.length;
  }

  Future<int> guardarListasDesdeApi(String jsonBody) async {
    final Map<String, dynamic> res = json.decode(jsonBody);
    final List<dynamic> data = res['data'] ?? [];
    final db = await database;
    final batch = db.batch();
    batch.delete('listas');

    for (final item in data) {
      final lista = ListaAlabanza.fromJson(item);
      batch.insert('listas', {
        'idlistas': lista.idlistas,
        'nombreLista': lista.nombreLista,
        'fechaCulto': lista.fechaCulto,
        'usuario': lista.usuario,
        'visibilidad': lista.visibilidad,
      });
    }
    await batch.commit(noResult: true);
    return data.length;
  }

  Future<int> guardarServiciosDesdeApi(String jsonBody) async {
    final Map<String, dynamic> res = json.decode(jsonBody);
    final List<dynamic> data = res['data'] ?? [];
    final db = await database;
    final batch = db.batch();
    batch.delete('servicios');

    for (final item in data) {
      final serv = Servicio.fromJson(item);
      batch.insert('servicios', {
        'idservicios': serv.idservicios,
        'idlistas': serv.idlistas,
        'idcantos': serv.idcantos,
        'tonoTocar': serv.tonoTocar,
        'orden': serv.orden,
      });
    }
    await batch.commit(noResult: true);
    return data.length;
  }

  // ==========================================
  // CONSULTAS RELACIONALES (SQL JOIN)
  // ==========================================

  Future<ListaAlabanza?> consultarProximaLista() async {
    final db = await database;
    final hoy = DateTime.now().toIso8601String().substring(0, 10);
    final usuarioActual = await SesionUsuario.obtenerUsuarioActual();

    // Si hay usuario logueado: públicas (1) OR privadas suyas (0 AND usuario = ?)
    // Si NO hay usuario logueado: solo públicas (visibilidad = 1)
    final String filtroVisibilidad = usuarioActual != null
        ? '(visibilidad = 1 OR (visibilidad = 0 AND usuario = ?))'
        : 'visibilidad = 1';

    final List<dynamic> argsFuturas = usuarioActual != null
        ? [usuarioActual, hoy]
        : [hoy];

    final res = await db.query(
      'listas',
      where: '$filtroVisibilidad AND fechaCulto >= ?',
      whereArgs: argsFuturas,
      orderBy: 'fechaCulto ASC',
      limit: 1,
    );

    if (res.isNotEmpty) return ListaAlabanza.fromJson(res.first);

    final List<dynamic> argsUltimas = usuarioActual != null
        ? [usuarioActual]
        : [];

    final ultimas = await db.query(
      'listas',
      where: filtroVisibilidad,
      whereArgs: argsUltimas,
      orderBy: 'fechaCulto DESC',
      limit: 1,
    );
    return ultimas.isNotEmpty ? ListaAlabanza.fromJson(ultimas.first) : null;
  }

  // Hace INNER JOIN entre servicios y cantos, devolviendo el Canto con su tonoTocar
    Future<List<CantoServicio>> consultarCantosDeLista(int idlistas) async {
    final db = await database;
    final resultados = await db.rawQuery(
      '''
      SELECT 
        c.idcantos,
        c.titulo,
        c.autor,
        c.letra,
        c.tono AS tonoOriginal,
        CASE WHEN s.tonoTocar != '' THEN s.tonoTocar ELSE c.tono END AS tonoTocar,
        c.velocidad,
        c.etiquetas
      FROM servicios s
      INNER JOIN cantos c ON s.idcantos = c.idcantos
      WHERE s.idlistas = ?
      ORDER BY s.orden ASC
    ''',
      [idlistas],
    );

    return resultados.map((fila) {
      final canto = Canto.fromJson({
        ...fila,
        'tono': fila['tonoTocar'], // Para que ListaProxima y Copiar sigan mostrando el tono a tocar
      });
      return CantoServicio(
        canto: canto,
        tonoOriginal: fila['tonoOriginal']?.toString() ?? '',
        tonoTocar: fila['tonoTocar']?.toString() ?? '',
      );
    }).toList();
  }

  // Actualiza tonoTocar en la tabla local "servicios"
  Future<void> actualizarTonoServicioLocal({
    required int idlistas,
    required int idcantos,
    required String nuevoTono,
  }) async {
    final db = await database;
    await db.update(
      'servicios',
      {'tonoTocar': nuevoTono},
      where: 'idlistas = ? AND idcantos = ?',
      whereArgs: [idlistas, idcantos],
    );
  }

  Future<List<Canto>> consultarTodosLosCantos() async {
    final db = await database;
    final resultados = await db.query(
      'cantos',
      orderBy: 'titulo COLLATE NOCASE ASC',
    );
    return resultados.map((fila) => Canto.fromJson(fila)).toList();
  }

    // Consulta todas las listas visibles para el usuario actual (ordenadas de más reciente a más antigua)
  Future<List<ListaAlabanza>> consultarListasDisponibles() async {
    final db = await database;
    final usuarioActual = await SesionUsuario.obtenerUsuarioActual();

    final String where = usuarioActual != null
        ? '(visibilidad = 1 OR (visibilidad = 0 AND usuario = ?))'
        : 'visibilidad = 1';
    final List<dynamic> args = usuarioActual != null ? [usuarioActual] : [];

    final res = await db.query(
      'listas',
      where: where,
      whereArgs: args,
      orderBy: 'fechaCulto DESC, idlistas DESC',
    );
    return res.map((f) => ListaAlabanza.fromJson(f)).toList();
  }

  // Agrega un canto a una lista en SQLite local
  Future<void> agregarCantoAListaLocal({
    required int idservicios,
    required int idlistas,
    required int idcantos,
    required String tonoTocar,
    required int orden,
  }) async {
    final db = await database;
    await db.insert('servicios', {
      'idservicios': idservicios,
      'idlistas': idlistas,
      'idcantos': idcantos,
      'tonoTocar': tonoTocar,
      'orden': orden,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // Guarda una lista recién creada y sus cantos en SQLite local
  Future<void> guardarNuevaListaLocal({
    required int idlistas,
    required String nombreLista,
    required String fechaCulto,
    required String usuario,
    required int visibilidad,
    required List<Map<String, dynamic>> cantosConTono,
  }) async {
    final db = await database;
    final batch = db.batch();

    batch.insert('listas', {
      'idlistas': idlistas,
      'nombreLista': nombreLista,
      'fechaCulto': fechaCulto,
      'usuario': usuario,
      'visibilidad': visibilidad,
    }, conflictAlgorithm: ConflictAlgorithm.replace);

    for (int i = 0; i < cantosConTono.length; i++) {
      batch.insert('servicios', {
        'idlistas': idlistas,
        'idcantos': cantosConTono[i]['idcantos'],
        'tonoTocar': cantosConTono[i]['tonoTocar'],
        'orden': i + 1,
      });
    }

    await batch.commit(noResult: true);
  }

  // Devuelve todas las etiquetas únicas registradas en SQLite
  Future<List<String>> consultarTodasEtiquetas() async {
    final db = await database;
    final res = await db.query(
      'etiquetas',
      columns: ['etiqueta'],
      distinct: true,
      orderBy: 'etiqueta COLLATE NOCASE ASC',
    );
    return res
        .map((f) => f['etiqueta']?.toString() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  // Devuelve un mapa { idlistas: [idcantos1, idcantos2, ...] } para filtrar listas por canto
  Future<Map<int, List<int>>> consultarMapaCantosPorLista() async {
    final db = await database;
    final res = await db.query('servicios', columns: ['idlistas', 'idcantos']);
    final Map<int, List<int>> mapa = {};

    for (final fila in res) {
      final idLista = fila['idlistas'] as int;
      final idCanto = fila['idcantos'] as int;
      mapa.putIfAbsent(idLista, () => []).add(idCanto);
    }
    return mapa;
  }

    // Actualiza una lista existente y reemplaza sus cantos en SQLite local
  Future<void> editarListaLocal({
    required int idlistas,
    required String nombreLista,
    required String fechaCulto,
    required int visibilidad,
    required List<Map<String, dynamic>> cantosConTono,
  }) async {
    final db = await database;
    final batch = db.batch();

    batch.update(
      'listas',
      {
        'nombreLista': nombreLista,
        'fechaCulto': fechaCulto,
        'visibilidad': visibilidad,
      },
      where: 'idlistas = ?',
      whereArgs: [idlistas],
    );

    batch.delete('servicios', where: 'idlistas = ?', whereArgs: [idlistas]);

    for (int i = 0; i < cantosConTono.length; i++) {
      batch.insert('servicios', {
        'idlistas': idlistas,
        'idcantos': cantosConTono[i]['idcantos'],
        'tonoTocar': cantosConTono[i]['tonoTocar'],
        'orden': i + 1,
      });
    }

    await batch.commit(noResult: true);
  }

  // Elimina una lista y sus cantos asociados en SQLite local
  Future<void> eliminarListaLocal(int idlistas) async {
    final db = await database;
    final batch = db.batch();
    batch.delete('servicios', where: 'idlistas = ?', whereArgs: [idlistas]);
    batch.delete('listas', where: 'idlistas = ?', whereArgs: [idlistas]);
    await batch.commit(noResult: true);
  }
}
