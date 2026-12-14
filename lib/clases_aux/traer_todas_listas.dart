class ListaAlabanza {
  final int idlistas;
  final String nombreLista;
  final String fechaCulto;
  final String usuario;
  final int visibilidad;

  ListaAlabanza({
    required this.idlistas,
    required this.nombreLista,
    required this.fechaCulto,
    required this.usuario,
    required this.visibilidad,
  });

  factory ListaAlabanza.fromJson(Map<String, dynamic> json) {
    return ListaAlabanza(
      idlistas: int.tryParse(json['idlistas'].toString()) ?? 0,
      nombreLista: json['nombreLista'] ?? 'Sin nombre',
      fechaCulto: json['fechaCulto'] ?? '',
      usuario: json['usuario'] ?? '',
      visibilidad: int.tryParse(json['visibilidad'].toString()) ?? 1,
    );
  }
}
