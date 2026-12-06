import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controller/location_controller.dart';
import '../controller/match_controller.dart';
import '../dto/match_dto.dart';
import '../dto/player_dto.dart';
import '../dto/stats_dto.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.matchId});
  final int matchId;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<MatchDTO?> _match = MatchController().getMatchById(
    widget.matchId,
  );
  String _query = '';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Estatísticas da partida')),
    body: FutureBuilder(
      future: _match,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final match = snapshot.data;
        if (match == null) {
          return Center(
            child: TextButton(
              onPressed: () => setState(
                () => _match = MatchController().getMatchById(widget.matchId),
              ),
              child: const Text('Partida indisponível. Tentar novamente'),
            ),
          );
        }
        final roster = _roster(match);
        final query = _query.trim().toLowerCase();
        final results = roster.where(
          (player) =>
              query.isEmpty ||
              player.playerName.toLowerCase().contains(query) ||
              player.jerseyNumber.contains(query),
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${match.teamOne.teamName} ${match.teamOneScore} × ${match.teamTwoScore} ${match.teamTwo.teamName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('${match.gameMode} · ${match.matchDate}'),
            if (match.location != null)
              TextButton.icon(
                onPressed: () => LocationController().openMatchLocationOnMaps(
                  widget.matchId,
                ),
                icon: const Icon(Icons.location_on),
                label: Text(match.location!.venueName),
              ),
            for (final team in [match.teamOne, match.teamTwo])
              ListTile(
                leading: const Icon(Icons.table_chart),
                title: Text('Estatísticas do time · ${team.teamName}'),
                subtitle: const Text(
                  'Tabela em paisagem · titulares e reservas',
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => _TeamTable(
                      match: match,
                      name: team.teamName,
                      players: roster
                          .where((p) => p.teamId == team.id)
                          .toList(),
                    ),
                  ),
                ),
              ),
            const Padding(
              padding: EdgeInsets.only(top: 14),
              child: Text('Estatísticas de jogador'),
            ),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Procurar por nome ou camisa',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
            if (results.isEmpty)
              const ListTile(title: Text('Nenhum jogador encontrado.')),
            for (final player in results)
              ListTile(
                title: Text('#${player.jerseyNumber} · ${player.playerName}'),
                subtitle: Text(player.teamName ?? ''),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => _PlayerStats(match: match, player: player),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

List<PlayerDTO> _roster(MatchDTO match) => match.roster.isNotEmpty
    ? match.roster
    : [...match.startersTeam1, ...match.startersTeam2];

StatsDTO? _stats(MatchDTO match, PlayerDTO player) =>
    match.stats.where((stat) => stat.playerId == player.idPlayer).firstOrNull;

StatsDTO _totals(MatchDTO match, List<PlayerDTO> players) {
  final ids = players.map((player) => player.idPlayer).toSet();
  final metrics = <String, dynamic>{
    for (final name in StatsDTO.metricNames) name: 0,
  };
  for (final stats in match.stats.where((s) => ids.contains(s.playerId))) {
    final columns = stats.toJson();
    for (final name in StatsDTO.metricNames) {
      metrics[name] = (metrics[name] as int) + (columns[name] as int);
    }
  }
  return StatsDTO.fromJson(metrics);
}

Map<String, String> _metrics(StatsDTO? s) {
  final seconds = s?.courtSeconds ?? 0;
  final made =
      (s?.onePointers ?? 0) + (s?.twoPointers ?? 0) + (s?.threePointers ?? 0);
  final attempted =
      made +
      (s?.missedOnePointers ?? 0) +
      (s?.missedTwoPointers ?? 0) +
      (s?.missedThreePointers ?? 0);
  String ratio(int? hit, int? missed) =>
      '${hit ?? 0}/${(hit ?? 0) + (missed ?? 0)}';
  return {
    'Tempo em quadra':
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
    'Pontos':
        '${(s?.onePointers ?? 0) + 2 * (s?.twoPointers ?? 0) + 3 * (s?.threePointers ?? 0)}',
    '1 ponto C/T': ratio(s?.onePointers, s?.missedOnePointers),
    '2 pontos C/T': ratio(s?.twoPointers, s?.missedTwoPointers),
    '3 pontos C/T': ratio(s?.threePointers, s?.missedThreePointers),
    'Aproveitamento': attempted == 0
        ? '—'
        : '${(made * 100 / attempted).toStringAsFixed(1)}%',
    'Rebotes ofensivos': '${s?.offensiveRebounds ?? 0}',
    'Rebotes defensivos': '${s?.defensiveRebounds ?? 0}',
    'Rebotes totais':
        '${(s?.offensiveRebounds ?? 0) + (s?.defensiveRebounds ?? 0)}',
    'Assistências': '${s?.assists ?? 0}',
    'Tocos': '${s?.blocks ?? 0}',
    'Roubos': '${s?.steals ?? 0}',
    'Perdas': '${s?.turnovers ?? 0}',
    'Faltas': '${s?.fouls ?? 0}',
  };
}

class _TeamTable extends StatefulWidget {
  const _TeamTable({
    required this.match,
    required this.name,
    required this.players,
  });
  final MatchDTO match;
  final String name;
  final List<PlayerDTO> players;

  @override
  State<_TeamTable> createState() => _TeamTableState();
}

class _TeamTableState extends State<_TeamTable> {
  final _horizontal = ScrollController();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.name),
      actions: [
        TextButton(
          onPressed: widget.players.isEmpty
              ? null
              : () => _report(context, widget.name, widget.players.length),
          child: const Text('Relatório do time'),
        ),
      ],
    ),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text(
            'C/T = convertidos/tentados. Deslize para ver todas as métricas.',
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Scrollbar(
              controller: _horizontal,
              child: SingleChildScrollView(
                controller: _horizontal,
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [
                    'Jogador',
                    ..._metrics(null).keys,
                  ].map((name) => DataColumn(label: Text(name))).toList(),
                  rows: [
                    for (final player in widget.players)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(
                              '#${player.jerseyNumber} · ${player.playerName}',
                            ),
                          ),
                          ..._metrics(
                            _stats(widget.match, player),
                          ).values.map((value) => DataCell(Text(value))),
                        ],
                      ),
                    DataRow(
                      cells: [
                        const DataCell(Text('Total do time')),
                        ..._metrics(
                          _totals(widget.match, widget.players),
                        ).values.map((value) => DataCell(Text(value))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _PlayerStats extends StatelessWidget {
  const _PlayerStats({required this.match, required this.player});
  final MatchDTO match;
  final PlayerDTO player;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(player.playerName)),
    body: ListView(
      children: [
        for (final item in _metrics(_stats(match, player)).entries)
          ListTile(title: Text(item.key), trailing: Text(item.value)),
        ListTile(
          title: const Text('Relatório do jogador'),
          trailing: const Text('R\$ 2,00'),
          onTap: () => _report(context, player.playerName, 1),
        ),
      ],
    ),
  );
}

Future<void> _report(
  BuildContext context,
  String name,
  int players,
) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    title: Text('Relatório · $name'),
    content: Text(
      '$players × R\$ 2,00 = R\$ ${players * 2},00\n\nPrévia do preço. Nenhuma cobrança é realizada.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: const Text('Fechar'),
      ),
    ],
  ),
);
