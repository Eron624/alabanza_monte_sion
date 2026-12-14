import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Canto {
  final int idcantos;
  final String titulo;
  final String autor;
  final String letra;
  final String tono;
  final int velocidad;
  final List<String> etiquetas;

  Canto({
    required this.idcantos,
    required this.titulo,
    required this.autor,
    required this.letra,
    required this.tono,
    required this.velocidad,
    required this.etiquetas,
  });

  factory Canto.fromJson(Map<String, dynamic> json) {
    List<String> listaEtiquetas = [];
    if (json['etiquetas'] != null) {
      if (json['etiquetas'] is String) {
        try {
          listaEtiquetas = List<String>.from(jsonDecode(json['etiquetas']));
        } catch (_) {
          listaEtiquetas = [];
        }
      } else if (json['etiquetas'] is List) {
        listaEtiquetas = List<String>.from(json['etiquetas']);
      }
    }

    return Canto(
      idcantos: int.tryParse(json['idcantos'].toString()) ?? 0,
      titulo: json['titulo'] ?? 'Sin título',
      autor: json['autor'] ?? 'Sin Autor',
      letra: json['letra'] ?? '',
      tono: json['tono'] ?? '-',
      velocidad: int.tryParse(json['velocidad'].toString()) ?? 0,
      etiquetas: listaEtiquetas,
    );
  }

  String get velocidadTexto {
    switch (velocidad) {
      case 1:
        return 'Rápida';
      case 2:
        return 'Media';
      case 3:
        return 'Lenta';
      default:
        return 'Normal';
    }
  }
}

const String _claveCantosGuardados = 'cantos_guardados_json';

// Lee los cantos ya guardados localmente (sin internet)
Future<List<Canto>> obtenerCantosLocales() async {
  final prefs = await SharedPreferences.getInstance();
  final String? jsonLocal = prefs.getString(_claveCantosGuardados);
  if (jsonLocal != null) {
    return convertirJsonALista(jsonLocal);
  }
  return [];
}

// Guarda el JSON descargado por el WebView en SharedPreferences
Future<List<Canto>> guardarYConvertirCantos(String respuestaBody) async {
  final Map<String, dynamic> datos = json.decode(respuestaBody);
  if (datos['success'] == true && datos['data'] != null) {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveCantosGuardados, respuestaBody);
    return convertirJsonALista(respuestaBody);
  }
  throw Exception('El JSON recibido no tiene el formato esperado.');
}

List<Canto> convertirJsonALista(String jsonString) {
  final Map<String, dynamic> respuestaJson = json.decode(jsonString);
  final List<dynamic> listaCantos = respuestaJson['data'] ?? [];
  return listaCantos.map((item) => Canto.fromJson(item)).toList();
}
