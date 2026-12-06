import 'scout_scaffold.dart';
import 'dart:async';

import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) => ScoutScaffold(
    tab: widget.tab,
    appBar: AppBar(title: const Text('Dados e privacidade')),
    body: FutureBuilder(
      future: _preferences,
      builder: (context, snapshot) {
        final prefs = snapshot.data;
        if (prefs == null)
          return const Center(child: CircularProgressIndicator());
        return ListView(
          children: [
            SwitchListTile(
              title: const Text('Compartilhar estatísticas das partidas'),
              subtitle: Text(
                StatisticsSync.configured
                    ? 'Envia placar e métricas por jogador ao abrir o app. Com permissão de localização, inclui a cidade. Nomes e números de camisa ficam no aparelho.'
                    : 'O servidor de sincronização ainda não foi configurado nesta instalação.',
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
              title: const Text('Compartilhar diagnósticos de uso'),
              subtitle: Text(
                Telemetry.configured
                    ? 'Envia eventos de navegação e diagnósticos de falhas ao Firebase.'
                    : 'O Firebase ainda não foi configurado nesta instalação.',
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
          ],
        );
      },
    ),
  );
}
