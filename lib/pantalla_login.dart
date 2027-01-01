import 'dart:async';
import 'dart:convert';

import 'package:alabanza_monte_sion/clases_aux/sesion_usuario.dart';
import 'package:alabanza_monte_sion/clases_aux/configuracion_app.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/services.dart'; // 👈 Agrega este import arriba

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _usuarioCtrl = TextEditingController();
  final _contraseCtrl = TextEditingController();
  bool _cargando = false;
  bool _ocultarPassword = true;

  Completer<String>? _completerLogin;
  final WebViewController _webController = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted);

  @override
  void initState() {
    super.initState();
    _webController.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (String url) async {
          if (_completerLogin == null || _completerLogin!.isCompleted) return;

          // Si ya estamos en api_usuarios.php tras el submit, leemos la respuesta JSON
          if (url.contains('api_usuarios.php')) {
            try {
              final rawResult = await _webController
                  .runJavaScriptReturningResult('document.body.innerText');
              String texto = rawResult.toString();
              if (texto.startsWith('"') && texto.endsWith('"')) {
                texto = jsonDecode(texto);
              }
              if (texto.contains('"success"') &&
                  !_completerLogin!.isCompleted) {
                _completerLogin!.complete(texto);
              }
            } catch (_) {}
          }
        },
      ),
    );
  }

  Future<void> _iniciarSesion() async {
    final usuario = _usuarioCtrl.text.trim();
    final contrase = _contraseCtrl.text;

    if (usuario.isEmpty || contrase.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa tu usuario y contraseña'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _cargando = true);

    try {
      // 1. Cargamos primero la raíz o API para resolver la cookie __test de InfinityFree
      await _webController.loadRequest(Uri.parse('https://alabanzamontesion.gt.tc/alabanza/includes/php/api_usuarios.php'));
      await Future.delayed(const Duration(seconds: 3));

      // 2. Enviamos el formulario POST real hacia api_usuarios.php
      _completerLogin = Completer<String>();
      final uEscaped = jsonEncode(usuario);
      final pEscaped = jsonEncode(contrase);

      await _webController.runJavaScript('''
        (function() {
          var form = document.createElement('form');
          form.method = 'POST';
          form.action = 'https://alabanzamontesion.gt.tc/alabanza/includes/php/api_usuarios.php';

          var inputU = document.createElement('input');
          inputU.type = 'hidden';
          inputU.name = 'usuario';
          inputU.value = $uEscaped;
          form.appendChild(inputU);

          var inputP = document.createElement('input');
          inputP.type = 'hidden';
          inputP.name = 'contrase';
          inputP.value = $pEscaped;
          form.appendChild(inputP);

          document.body.appendChild(form);
          form.submit();
        })();
      ''');

      final respStr = await _completerLogin!.future.timeout(
        const Duration(seconds: 15),
      );
      final respJson = json.decode(respStr);

      if (respJson['success'] == true && respJson['data'] != null) {
        final data = respJson['data'];
        await SesionUsuario.guardarSesion(
          usuario: data['usuario'],
          primerNombre: data['primer_nombre'] ?? '',
          segundoNombre: data['segundo_nombre'] ?? '',
          apellPat: data['apell_pat'] ?? '',
          apellMat: data['apell_mat'] ?? '',
          celular: data['celular'] ?? '',
          tipoUsr: int.tryParse(data['tipo_usr'].toString()) ?? 0,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Bienvenido, ${data['primer_nombre'] ?? data['usuario']}',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        throw Exception(respJson['error'] ?? 'Credenciales incorrectas');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  void dispose() {
    _usuarioCtrl.dispose();
    _contraseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool esOscuro = Theme.of(context).brightness == Brightness.dark;
    final Color colorPrimario = ConfiguracionApp.colorAcentoNotifier.value;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colorPrimario,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Iniciar Sesión',
          style: TextStyle(
            color: Colors.white,
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          SizedBox(
            width: 1,
            height: 1,
            child: Opacity(
              opacity: 0.01,
              child: WebViewWidget(controller: _webController),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/images/img_logo_sfr.png',
                    height: 90,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Alabanza Monte Sión',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Inicia sesión para ver tus listas privadas',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      color: esOscuro ? Colors.white70 : Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _usuarioCtrl,
                    keyboardType: TextInputType.visiblePassword, // Desactiva sugerencias/espacios automáticos del teclado
                    autocorrect: false,
                    inputFormatters: [
                      FilteringTextInputFormatter.deny(
                        RegExp(r'\s'),
                      ), // Bloquea cualquier espacio en blanco
                    ],
                    decoration: InputDecoration(
                      labelText: 'Usuario',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _contraseCtrl,
                    obscureText: _ocultarPassword,
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _ocultarPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setState(() => _ocultarPassword = !_ocultarPassword);
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _cargando ? null : _iniciarSesion,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorPrimario,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: _cargando
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Text(
                            'Entrar',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
