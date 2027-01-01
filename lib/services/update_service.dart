import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateService {
  static String _construirUrlFuente() {
    final host = ['raw', 'githubusercontent', 'com'].join('.');
    return Uri.https(
      host,
      '/Eron624/alabanza_monte_sion/main/source.json',
      {'t': DateTime.now().millisecondsSinceEpoch.toString()},
    ).toString();
  }

  static Future<void> checkForUpdate(BuildContext context) async {
    try {
      final response = await http.get(Uri.parse(_construirUrlFuente()));
      if (response.statusCode != 200) return;

      final data = jsonDecode(response.body);
      final latest = data['apps'][0]['versions'][0];

      final String remoteVersion = latest['version'];
      final String notes = latest['localizedDescription'] ?? '';
      final String? androidUrl = latest['androidDownloadURL'];
      final String? iosUrl = latest['downloadURL'];

      final packageInfo = await PackageInfo.fromPlatform();
      if (!_isNewerVersion(packageInfo.version, remoteVersion)) return;

      if (context.mounted) {
        _showUpdateDialog(
          context: context,
          version: remoteVersion,
          notes: notes,
          androidUrl: androidUrl,
          iosUrl: iosUrl,
        );
      }
    } catch (e) {
      debugPrint('Error buscando actualización: $e');
    }
  }

  static bool _isNewerVersion(String current, String remote) {
    final currParts = current.split('.').map(int.parse).toList();
    final remParts = remote.split('.').map(int.parse).toList();
    for (int i = 0; i < remParts.length; i++) {
      final curr = i < currParts.length ? currParts[i] : 0;
      if (remParts[i] > curr) return true;
      if (remParts[i] < curr) return false;
    }
    return false;
  }

  static void _showUpdateDialog({
    required BuildContext context,
    required String version,
    required String notes,
    String? androidUrl,
    String? iosUrl,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Nueva versión $version disponible'),
        content: Text(notes),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Más tarde'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (Platform.isAndroid && androidUrl != null) {
                _updateAndroid(androidUrl);
              } else if (Platform.isIOS) {
                _updateIOS(iosUrl);
              }
            },
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
  }

  static void _updateAndroid(String apkUrl) {
    OtaUpdate()
        .execute(apkUrl, destinationFilename: 'AlabanzaMonteSion.apk')
        .listen((OtaEvent event) {
          debugPrint('Descarga Android: ${event.status} (${event.value}%)');
        });
  }

  static Future<void> _updateIOS(String? fallbackIpaUrl) async {
    final baristoreUri = Uri.parse('baristore://');
    if (await canLaunchUrl(baristoreUri)) {
      await launchUrl(baristoreUri);
    } else if (fallbackIpaUrl != null) {
      await launchUrl(
        Uri.parse(fallbackIpaUrl),
        mode: LaunchMode.externalApplication,
      );
    }
  }
}
