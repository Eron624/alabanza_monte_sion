import 'package:alabanza_monte_sion/clases_aux/traer_todos_cantos.dart';

class Etiqueta {
  final int idetiquetas;
  final String etiqueta;

  Etiqueta({required this.idetiquetas, required this.etiqueta});

  factory Etiqueta.fromJson(Map<String, dynamic> json) {
    return Etiqueta(
      idetiquetas: int.tryParse(json['idetiquetas'].toString()) ?? 0,
      etiqueta: json['etiqueta'] ?? '',
    );
  }
}

class Servicio {
  final int idservicios;
  final int idlistas;
  final int idcantos;
  final String tonoTocar;
  final int orden;

  Servicio({
    required this.idservicios,
    required this.idlistas,
    required this.idcantos,
    required this.tonoTocar,
    required this.orden,
  });

  factory Servicio.fromJson(Map<String, dynamic> json) {
    return Servicio(
      idservicios: int.tryParse(json['idservicios'].toString()) ?? 0,
      idlistas: int.tryParse(json['idlistas'].toString()) ?? 0,
      idcantos: int.tryParse(json['idcantos'].toString()) ?? 0,
      tonoTocar: json['tonoTocar'] ?? '',
      orden: int.tryParse(json['orden'].toString()) ?? 0,
    );
  }
}

// Agrega esta clase pequeña al final de lib/clases_aux/modelos_extra.dart
class CantoServicio {
  final Canto canto;
  final String tonoOriginal;
  final String tonoTocar;

  CantoServicio({
    required this.canto,
    required this.tonoOriginal,
    required this.tonoTocar,
  });
}
