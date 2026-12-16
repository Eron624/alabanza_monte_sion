import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

enum JavaScriptMode { unrestricted, disabled }

class NavigationDelegate {
  final FutureOr<void> Function(String url)? onPageFinished;
  NavigationDelegate({this.onPageFinished});
}

class WebViewController {
  NavigationDelegate? _delegate;
  String _ultimoContenido = '';
  static String? _cookieGuardada;

  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}

  Future<void> setNavigationDelegate(NavigationDelegate delegate) async {
    _delegate = delegate;
  }

  Future<void> runJavaScript(String script) async {
    if (script.contains('innerText = ""')) {
      _ultimoContenido = '';
    }
  }

  Future<Object> runJavaScriptReturningResult(String script) async {
    return jsonEncode(_ultimoContenido);
  }

  Future<void> loadRequest(Uri uri) async {
        const scriptPy = r'''
import sys, subprocess, re, json

url = sys.argv[1]
cookie_previa = sys.argv[2]
ua = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"

def curl_get(target_url, cookie_val):
    cmd = ["curl", "-s", "-L", "--max-time", "12", "-A", ua]
    if cookie_val:
        cmd += ["-H", f"Cookie: {cookie_val}"]
    cmd.append(target_url)
    return subprocess.check_output(cmd).decode("utf-8", errors="ignore")

try:
    body = curl_get(url, cookie_previa)
    cookie_nueva = cookie_previa
    if "slowAES.decrypt" in body or "<script" in body:
        nums = re.findall(r'toNumbers\("([a-f0-9]+)"\)', body)
        if len(nums) >= 3:
            key_hex, iv_hex, cipher_hex = nums[0], nums[1], nums[2]
            proc = subprocess.Popen(
                ["openssl", "enc", "-d", "-aes-128-cbc", "-nopad", "-K", key_hex, "-iv", iv_hex],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE
            )
            dec, _ = proc.communicate(bytes.fromhex(cipher_hex))
            cookie_nueva = "__test=" + dec.hex()
            sep = "&" if "?" in url else "?"
            body = curl_get(url + sep + "i=1", cookie_nueva)
    print(json.dumps({"ok": True, "cookie": cookie_nueva, "body": body.strip()}))
except Exception as e:
    print(json.dumps({"ok": False, "error": str(e)}))
''';

    try {
      final res = await Process.run('python3', [
        '-c',
        scriptPy,
        uri.toString(),
        _cookieGuardada ?? '',
      ]);

      final salida = res.stdout.toString().trim();
      debugPrint(
        'BRIDGE [${uri.path}]: ${salida.length > 180 ? salida.substring(0, 180) : salida}',
      );

      if (salida.isNotEmpty) {
        final data = jsonDecode(salida);
        if (data['ok'] == true) {
          if (data['cookie'] != null && data['cookie'].toString().isNotEmpty) {
            _cookieGuardada = data['cookie'].toString();
          }
          _ultimoContenido = data['body'].toString();
        } else {
          _ultimoContenido = jsonEncode({
            'success': false,
            'message': data['error'] ?? 'Error de red',
          });
        }
      } else {
        debugPrint('BRIDGE STDERR: ${res.stderr}');
        _ultimoContenido = jsonEncode({
          'success': false,
          'message': res.stderr.toString(),
        });
      }
    } catch (e) {
      debugPrint('BRIDGE EXCEPTION: $e');
      _ultimoContenido = jsonEncode({
        'success': false,
        'message': e.toString(),
      });
    }

    Future.delayed(const Duration(milliseconds: 50), () {
      _delegate?.onPageFinished?.call(uri.toString());
    });
  }
}

class WebViewWidget extends StatelessWidget {
  final WebViewController controller;
  const WebViewWidget({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
