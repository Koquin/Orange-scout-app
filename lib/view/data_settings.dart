import 'app_language.dart';
import 'scout_scaffold.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/statistics_sync.dart';
import '../data/telemetry.dart';

class DataSettings extends StatefulWidget {
  const DataSettings({super.key, this.tab = ScoutTab.modes});
  final ScoutTab tab;
  static const telemetryPreference = 'share_diagnostics';

  @override
  State<DataSettings> createState() => _DataSettingsState();
}

class _DataSettingsState extends State<DataSettings> {
  late final _preferences = SharedPreferences.getInstance();

  Future<void> _showPhotoCredits() async {
    final credits = await rootBundle.loadString(
      'assets/images/mode-photo-credits.txt',
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.l('Photo credits', 'Créditos das fotos')),
        content: SelectableText(
          '${context.l('The images were cropped and resized for the game cards. The 5 × 5 and 3 × 3 photos are shared under the licenses below.', 'As imagens foram recortadas e redimensionadas para os cartões. As fotos de 5 × 5 e 3 × 3 são distribuídas sob as licenças abaixo.')}\n\n$credits',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l('Close', 'Fechar')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ScoutScaffold(
    tab: widget.tab,
    appBar: AppBar(
      title: Text(context.l('Settings and privacy', 'Dados e privacidade')),
    ),
    body: FutureBuilder(
      future: _preferences,
      builder: (context, snapshot) {
        final prefs = snapshot.data;
        if (prefs == null)
          return const Center(child: CircularProgressIndicator());
        return ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(context.l('Language', 'Idioma')),
              trailing: DropdownButton<String>(
                value: Localizations.localeOf(context).languageCode,
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'pt', child: Text('Português')),
                ],
                onChanged: (code) {
                  if (code != null) changeLanguage(context, code);
                },
              ),
            ),
            SwitchListTile(
              title: Text(
                context.l(
                  'Share match statistics',
                  'Compartilhar estatísticas das partidas',
                ),
              ),
              subtitle: Text(
                StatisticsSync.configured
                    ? context.l(
                        'Sends scores and player statistics when the app opens. With location permission, it includes the city. This sync excludes names and jersey numbers.',
                        'Envia placar e métricas por jogador ao abrir o app. Com permissão de localização, inclui a cidade. Essa sincronização omite nomes e números de camisa.',
                      )
                    : context.l(
                        'The sync server has not been configured for this installation.',
                        'O servidor de sincronização ainda não foi configurado nesta instalação.',
                      ),
              ),
              value: prefs.getBool(StatisticsSync.preference) ?? false,
              onChanged: !StatisticsSync.configured
                  ? null
                  : (enabled) async {
                      await prefs.setBool(StatisticsSync.preference, enabled);
                      if (mounted) setState(() {});
                      if (enabled) unawaited(StatisticsSync.instance.flush());
                    },
            ),
            SwitchListTile(
              title: Text(
                context.l(
                  'Share usage diagnostics',
                  'Compartilhar diagnósticos de uso',
                ),
              ),
              subtitle: Text(
                Telemetry.configured
                    ? context.l(
                        'Sends navigation events and crash diagnostics to Firebase.',
                        'Envia eventos de navegação e diagnósticos de falhas ao Firebase.',
                      )
                    : context.l(
                        'Firebase has not been configured for this installation.',
                        'O Firebase ainda não foi configurado nesta instalação.',
                      ),
              ),
              value: prefs.getBool(DataSettings.telemetryPreference) ?? false,
              onChanged: !Telemetry.configured
                  ? null
                  : (enabled) async {
                      await prefs.setBool(
                        DataSettings.telemetryPreference,
                        enabled,
                      );
                      if (mounted) setState(() {});
                      await Telemetry.instance.configure(enabled);
                    },
            ),
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: Text(context.l('Photo credits', 'Créditos das fotos')),
              onTap: _showPhotoCredits,
            ),
          ],
        );
      },
    ),
  );
}
