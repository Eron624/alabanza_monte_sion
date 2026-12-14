class TransportadorTonos {
  static const List<String> _escalaSostenidos = [
    'C',
    'C#',
    'D',
    'D#',
    'E',
    'F',
    'F#',
    'G',
    'G#',
    'A',
    'A#',
    'B',
  ];

  static const List<String> _escalaBemoles = [
    'C',
    'Db',
    'D',
    'Eb',
    'E',
    'F',
    'Gb',
    'G',
    'Ab',
    'A',
    'Bb',
    'B',
  ];

  static const Map<String, int> _indiceNota = {
    'C': 0,
    'B#': 0,
    'C#': 1,
    'Db': 1,
    'D': 2,
    'D#': 3,
    'Eb': 3,
    'E': 4,
    'Fb': 4,
    'F': 5,
    'E#': 5,
    'F#': 6,
    'Gb': 6,
    'G': 7,
    'G#': 8,
    'Ab': 8,
    'A': 9,
    'A#': 10,
    'Bb': 10,
    'B': 11,
    'Cb': 11,
  };
  
  static const Map<String, String> _mapaAmericanoALatino = {
    'C': 'Do',
    'D': 'Re',
    'E': 'Mi',
    'F': 'Fa',
    'G': 'Sol',
    'A': 'La',
    'B': 'Si',
  };

  static String formatearNotacion(String acorde, {required bool usarLatina}) {
    if (!usarLatina || acorde.trim().isEmpty) return acorde;

    if (acorde.contains('/')) {
      return acorde
          .split('/')
          .map((parte) => formatearNotacion(parte, usarLatina: true))
          .join('/');
    }

    final match = RegExp(r'^([A-G])([#b]?)(.*)$').firstMatch(acorde.trim());
    if (match == null) return acorde;

    final letraBase = match.group(1)!;
    final alteracion = match.group(2)!;
    final sufijo = match.group(3)!;

    final notaLatina = _mapaAmericanoALatino[letraBase] ?? letraBase;
    return '$notaLatina$alteracion$sufijo';
  }

  // Extrae la nota raíz limpia (ej. de "Bm7" -> "B", de "F#m" -> "F#", de "Bb" -> "Bb")
  static String _extraerRaiz(String tono) {
    final match = RegExp(r'^([A-G][#b]?)').firstMatch(tono.trim());
    return match?.group(1) ?? '';
  }

  // Calcula cuántos semitonos hay entre tonoOriginal y tonoDestino
  static int calcularSemitonos(String tonoOriginal, String tonoDestino) {
    final raizOrig = _extraerRaiz(tonoOriginal);
    final raizDest = _extraerRaiz(tonoDestino);

    final idxOrig = _indiceNota[raizOrig];
    final idxDest = _indiceNota[raizDest];

    if (idxOrig == null || idxDest == null) return 0;
    return (idxDest - idxOrig) % 12;
  }

  // Transporta un acorde completo, incluyendo bajos invertidos (ej. "G/B" -> "F/A")
  static String transportarAcorde(
    String acordeCompleto,
    int semitonos, {
    bool usarBemoles = false,
  }) {
    if (semitonos == 0 || acordeCompleto.trim().isEmpty) return acordeCompleto;

    // Si tiene bajo invertido (ej. "D/F#"), transporta ambas partes por separado
    if (acordeCompleto.contains('/')) {
      return acordeCompleto
          .split('/')
          .map(
            (parte) => _transportarNotaSimple(
              parte,
              semitonos,
              usarBemoles: usarBemoles,
            ),
          )
          .join('/');
    }

    return _transportarNotaSimple(
      acordeCompleto,
      semitonos,
      usarBemoles: usarBemoles,
    );
  }

  static String _transportarNotaSimple(
    String acorde,
    int semitonos, {
    required bool usarBemoles,
  }) {
    final match = RegExp(r'^([A-G][#b]?)(.*)$').firstMatch(acorde.trim());
    if (match == null) return acorde;

    final notaBase = match.group(1)!;
    final sufijo = match.group(2)!; // Ej. "m7", "sus4", "maj7", etc.

    final idx = _indiceNota[notaBase];
    if (idx == null) return acorde;

    final nuevoIdx = (idx + semitonos + 12) % 12;
    final escala = usarBemoles ? _escalaBemoles : _escalaSostenidos;
    return '${escala[nuevoIdx]}$sufijo';
  }
}
