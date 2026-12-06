import 'scout_theme.dart';
import 'scout_scaffold.dart';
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
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScoutScaffold(
    tab: ScoutTab.history,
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
        void openPlayers(String query) => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => _PlayerSearch(match: match, initialQuery: query),
          ),
        );
        final search = _search;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
              children: [
                Text(
                  '${match.teamOne.teamName}  ${match.teamOneScore} × ${match.teamTwoScore}  ${match.teamTwo.teamName}',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  '${match.gameMode.replaceAll('x', ' × ')} · ${match.matchDate}',
                  style: const TextStyle(color: ScoutColors.muted),
                ),
                if (match.location != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => LocationController()
                          .openMatchLocationOnMaps(widget.matchId),
                      icon: const Icon(Icons.location_on_outlined),
                      label: Text(match.location!.venueName),
                    ),
                  ),
                const SizedBox(height: 16),
                for (final team in [match.teamOne, match.teamTwo])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        title: const Text(
                          'Estatísticas do time',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('${team.teamName} · Tabela em paisagem'),
                        trailing: const Icon(
                          Icons.chevron_right,
                          color: ScoutColors.accent,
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
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  'Estatísticas de jogador',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: search,
                  decoration: const InputDecoration(
                    labelText: 'Procurar jogador',
                    hintText: 'Nome ou número da camisa',
                    prefixIcon: Icon(Icons.search),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: openPlayers,
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => openPlayers(search.text),
                  child: const Text('Estatísticas de jogador'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _PlayerSearch extends StatefulWidget {
  const _PlayerSearch({required this.match, required this.initialQuery});

  final MatchDTO match;
  final String initialQuery;

  @override
  State<_PlayerSearch> createState() => _PlayerSearchState();
}

class _PlayerSearchState extends State<_PlayerSearch> {
  late final _search = TextEditingController(text: widget.initialQuery);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final players = _roster(widget.match)
        .where(
          (player) =>
              player.playerName.toLowerCase().contains(query) ||
              player.jerseyNumber.contains(query),
        )
        .toList();
    return ScoutScaffold(
      tab: ScoutTab.history,
      appBar: AppBar(title: const Text('Procurar jogador')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            children: [
              TextField(
                controller: _search,
                decoration: const InputDecoration(
                  labelText: 'Nome ou número da camisa',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 16),
              if (players.isEmpty) const Text('Nenhum jogador encontrado.'),
              for (final player in players)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: JerseyBadge(player.jerseyNumber),
                      title: Text(
                        player.playerName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(player.teamName ?? ''),
                      trailing: const Icon(
                        Icons.chevron_right,
                        color: ScoutColors.accent,
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _PlayerStats(match: widget.match, player: player),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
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
  Widget build(BuildContext context) => ScoutScaffold(
    tab: ScoutTab.history,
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
                  headingRowColor: const WidgetStatePropertyAll(
                    ScoutColors.recessed,
                  ),
                  headingTextStyle: const TextStyle(
                    color: ScoutColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                  headingRowHeight: 42,
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 36,
                  columnSpacing: 18,
                  dividerThickness: 0.5,
                  columns: [
                    'Jogador',
                    ..._metrics(null).keys,
                  ].map((name) => DataColumn(label: Text(name))).toList(),
                  rows: [
                    for (final (index, player) in widget.players.indexed)
                      DataRow(
                        color: WidgetStatePropertyAll(
                          index.isEven
                              ? ScoutColors.surface
                              : ScoutColors.background,
                        ),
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
                      color: const WidgetStatePropertyAll(ScoutColors.selected),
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
  Widget build(BuildContext context) => ScoutScaffold(
    tab: ScoutTab.history,
    appBar: AppBar(title: Text(player.playerName)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
          children: [
            Card(
              child: ListTile(
                leading: JerseyBadge(player.jerseyNumber),
                title: Text(
                  player.playerName,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(player.teamName ?? 'Estatísticas da partida'),
              ),
            ),
            const SizedBox(height: 12),
            for (final item in _metrics(_stats(match, player)).entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Card(
                  child: ListTile(
                    dense: true,
                    title: Text(item.key),
                    trailing: Text(
                      item.value,
                      style: const TextStyle(
                        color: ScoutColors.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => _report(context, player.playerName, 1),
              child: const Text('Relatório do jogador · R\$ 2,00'),
            ),
          ],
        ),
      ),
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
