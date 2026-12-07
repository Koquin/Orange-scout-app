import '../util/player_label.dart';
import 'app_language.dart';
import 'scout_theme.dart';
import 'scout_scaffold.dart';
import '../data/telemetry.dart';
// lib/view/gameScreen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Import your DTOs
import 'package:orange_scout/dto/location_dto.dart';
import 'package:orange_scout/dto/match_dto.dart';
import 'package:orange_scout/dto/player_dto.dart';
import 'package:orange_scout/dto/stats_dto.dart';
import 'package:orange_scout/dto/team_dto.dart';

// Import your controllers
import 'package:orange_scout/controller/match_controller.dart';
import 'package:orange_scout/controller/player_controller.dart';
import 'package:orange_scout/util/persistent_snackbar.dart';

import 'mainScreen.dart';
import 'statScreen.dart';
import '../dto/match_action.dart';

const _statActions = {
  'onePointers': (
    icon: '1PointActionIcon',
    en: '1 point made',
    pt: '1 ponto convertido',
  ),
  'twoPointers': (
    icon: '2PointActionIcon',
    en: '2 points made',
    pt: '2 pontos convertidos',
  ),
  'threePointers': (
    icon: '3PointActionIcon',
    en: '3 points made',
    pt: '3 pontos convertidos',
  ),
  'missedOnePointers': (
    icon: '1PointMissedActionIcon',
    en: 'Missed 1-point shot',
    pt: 'Arremesso de 1 ponto errado',
  ),
  'missedTwoPointers': (
    icon: '2PointMissedActionIcon',
    en: 'Missed 2-point shot',
    pt: 'Arremesso de 2 pontos errado',
  ),
  'missedThreePointers': (
    icon: '3PointMissedActionIcon',
    en: 'Missed 3-point shot',
    pt: 'Arremesso de 3 pontos errado',
  ),
  'assists': (icon: 'AssistActionIcon', en: 'Assist', pt: 'Assistência'),
  'blocks': (icon: 'BlockActionIcon', en: 'Block', pt: 'Toco'),
  'steals': (icon: 'StealActionIcon', en: 'Steal', pt: 'Roubada'),
  'offensiveRebounds': (
    icon: 'OffensiveReboundActionIcon',
    en: 'Offensive rebound',
    pt: 'Rebote ofensivo',
  ),
  'defensiveRebounds': (
    icon: 'DefensiveReboundActionIcon',
    en: 'Defensive rebound',
    pt: 'Rebote defensivo',
  ),
  'turnovers': (
    icon: 'TurnOverActionIcon',
    en: 'Turnover',
    pt: 'Perda de bola',
  ),
  'fouls': (icon: 'FoulActionIcon', en: 'Foul', pt: 'Falta'),
};

class GameScreen extends StatefulWidget {
  final TeamDTO team1;
  final TeamDTO team2;
  final List<PlayerDTO> startersTeam1;
  final List<PlayerDTO> startersTeam2;
  final String gameMode;
  final List<StatsDTO> initialPlayerStats;
  final List<MatchAction> initialActions;
  final List<PlayerDTO> roster;
  final int userId;
  final int? matchId; // Nullable for new matches
  final int teamOneScore;
  final int teamTwoScore;
  final Future<LocationDTO?>? matchLocation;

  const GameScreen({
    super.key,
    required this.team1,
    required this.team2,
    required this.startersTeam1,
    required this.startersTeam2,
    required this.gameMode,
    required this.initialPlayerStats,
    this.initialActions = const [],
    this.roster = const [],
    required this.userId,
    this.matchId,
    required this.teamOneScore,
    required this.teamTwoScore,
    this.matchLocation,
  });

  @override
  _GameScreenState createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  final MatchController _matchController = MatchController();
  final PlayerController _playerController = PlayerController();

  final ScrollController _team1ScrollController = ScrollController();
  final ScrollController _team2ScrollController = ScrollController();

  final List<MatchAction> team1Actions = [];
  final List<MatchAction> team2Actions = [];

  PlayerDTO? selectedPlayer;
  TeamDTO? selectedTeam;
  Map<int, StatsDTO> playerStats = {}; // Map player ID to StatsDTO
  Future<void> _pendingSave = Future.value();
  final Stopwatch _courtClock = Stopwatch();
  final Map<int, int> _courtMilliseconds = {};
  Timer? _checkpoint;
  bool _finishing = false;
  bool _discarded = false;
  bool _clockPaused = false;
  LocationDTO? _matchLocation;

  int teamOneScore = 0;
  int teamTwoScore = 0;
  int? currentMatchId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // FIX: Conditionally add match_id_initial or convert to String if null
    final Map<String, Object> screenParams = {'game_mode': widget.gameMode};
    if (widget.matchId != null) {
      screenParams['match_id_initial'] =
          widget.matchId!; // It's an int, so it's fine
    } else {
      // Option 1: Don't send if null (cleaner)
      // Option 2: Send as a string like 'new_match'
      screenParams['match_id_initial'] = 'new_match'; // Example of Option 2
    }

    Telemetry.instance.logScreenView(
      screenName: 'GameScreen',
      screenClass: 'GameScreenState',
      parameters: screenParams, // Use the prepared map
    );

    teamOneScore = widget.teamOneScore;
    teamTwoScore = widget.teamTwoScore;
    currentMatchId = widget.matchId;

    _initializePlayerStats();
    _restoreActions();
    _courtClock.start();
    _checkpoint = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _saveMatchProgress(isFinished: false),
    );
    unawaited(_saveMatchProgress(isFinished: false));
    unawaited(_captureMatchLocation());
  }

  void _restoreActions() {
    final actions = widget.initialActions.isNotEmpty
        ? widget.initialActions
        : _actionsFromTotals();
    for (final action in actions) {
      if (!_statActions.containsKey(action.stat)) continue;
      if (action.side == 1) team1Actions.add(action);
      if (action.side == 2) team2Actions.add(action);
    }
  }

  List<MatchAction> _actionsFromTotals() {
    final roster = {
      for (final player in [
        ...widget.roster,
        ...widget.startersTeam1,
        ...widget.startersTeam2,
      ])
        player.idPlayer: player,
    };
    final homeIds = widget.startersTeam1
        .map((player) => player.idPlayer)
        .toSet();
    final awayIds = widget.startersTeam2
        .map((player) => player.idPlayer)
        .toSet();
    final actions = <MatchAction>[];
    for (final stats in widget.initialPlayerStats) {
      if (stats.playerId == null) continue;
      final player = roster[stats.playerId];
      final side = switch (player?.teamId) {
        final id? when id == widget.team1.id => 1,
        final id? when id == widget.team2.id => 2,
        _ when homeIds.contains(stats.playerId) => 1,
        _ when awayIds.contains(stats.playerId) => 2,
        _
            when widget.team1.teamName != widget.team2.teamName &&
                stats.teamName == widget.team1.teamName =>
          1,
        _
            when widget.team1.teamName != widget.team2.teamName &&
                stats.teamName == widget.team2.teamName =>
          2,
        _ => null,
      };
      if (side == null) continue;
      final label = player == null
          ? stats.playerJersey ?? '—'
          : abbreviatePlayerName(player.playerName);
      final data = stats.toJson();
      for (final key in _statActions.keys) {
        final count = data[key] as int;
        if (count > 0) {
          actions.add(
            MatchAction(side: side, stat: key, player: label, count: count),
          );
        }
      }
    }
    return actions;
  }

  Future<void> _captureMatchLocation() async {
    try {
      final location = await widget.matchLocation;
      if (!mounted || _discarded || location == null) return;
      _matchLocation = location;
      if (!_finishing) unawaited(_saveMatchProgress(isFinished: false));
    } catch (_) {
      // A location fix is optional for a match.
    }
  }

  void _initializePlayerStats() {
    if (widget.initialPlayerStats.isNotEmpty) {
      for (var statDTO in widget.initialPlayerStats) {
        if (statDTO.playerId != null) {
          playerStats[statDTO.playerId!] = statDTO.copyWith(
            matchId: currentMatchId,
          ); // Ensure matchId is updated
          debugPrint("Resuming stats for player ${statDTO.playerId}");
        }
      }
      Telemetry.instance.logEvent(
        name: 'game_resumed',
        parameters: {'match_id': currentMatchId},
      );
    } else {
      for (var player in widget.startersTeam1) {
        playerStats[player.idPlayer!] = StatsDTO(
          matchId:
              currentMatchId, // matchId can be null initially for new games
          playerId: player.idPlayer!,
          threePointers: 0,
          twoPointers: 0,
          onePointers: 0,
          missedThreePointers: 0,
          missedTwoPointers: 0,
          missedOnePointers: 0,
          steals: 0,
          turnovers: 0,
          blocks: 0,
          assists: 0,
          offensiveRebounds: 0,
          defensiveRebounds: 0,
          fouls: 0,
          playerJersey: player.jerseyNumber,
          teamName: widget.team1.teamName,
        );
      }
      for (var player in widget.startersTeam2) {
        playerStats[player.idPlayer!] = StatsDTO(
          matchId:
              currentMatchId, // matchId can be null initially for new games
          playerId: player.idPlayer!,
          threePointers: 0,
          twoPointers: 0,
          onePointers: 0,
          missedThreePointers: 0,
          missedTwoPointers: 0,
          missedOnePointers: 0,
          steals: 0,
          turnovers: 0,
          blocks: 0,
          assists: 0,
          offensiveRebounds: 0,
          defensiveRebounds: 0,
          fouls: 0,
          playerJersey: player.jerseyNumber,
          teamName: widget.team2.teamName,
        );
      }
      Telemetry.instance.logEvent(
        name: 'new_game_started',
        parameters: {'game_mode': widget.gameMode},
      );
    }
  }

  void _commitCourtTime() {
    final milliseconds = _courtClock.elapsedMilliseconds;
    _courtClock.reset();
    for (final player in [...widget.startersTeam1, ...widget.startersTeam2]) {
      final id = player.idPlayer!;
      _courtMilliseconds.update(
        id,
        (time) => time + milliseconds,
        ifAbsent: () => milliseconds,
      );
    }
  }

  void _toggleClock() {
    setState(() {
      _clockPaused = !_clockPaused;
      if (_clockPaused) {
        _courtClock.stop();
        _commitCourtTime();
      } else {
        _courtClock.start();
      }
    });
    unawaited(_saveMatchProgress(isFinished: false));
  }

  Color _statColor(String key) {
    if (key.startsWith('missed') || key == 'turnovers' || key == 'fouls') {
      return Colors.red;
    }
    return key.endsWith('Pointers') ? Colors.green : Colors.yellow;
  }

  String _statLabel(String key) {
    final stat = _statActions[key]!;
    return context.l(stat.en, stat.pt);
  }

  void updateStat(int playerId, String statKey) {
    setState(() {
      if (!playerStats.containsKey(playerId)) {
        playerStats[playerId] = StatsDTO(
          matchId: currentMatchId,
          playerId: playerId,
          threePointers: 0,
          twoPointers: 0,
          onePointers: 0,
          missedThreePointers: 0,
          missedTwoPointers: 0,
          missedOnePointers: 0,
          steals: 0,
          turnovers: 0,
          blocks: 0,
          assists: 0,
          offensiveRebounds: 0,
          defensiveRebounds: 0,
          fouls: 0,
        );
      }

      final currentStats = playerStats[playerId]!;
      playerStats[playerId] = _incrementStat(currentStats, statKey);

      Telemetry.instance.logEvent(
        name: 'stat_updated',
        parameters: {
          'player_id': playerId,
          'stat_key': statKey,
          'new_value': playerStats[playerId]!
              .toJson()[statKey], // To get the value as String/num for the log
          'game_mode': widget.gameMode,
        },
      );
    });
  }

  StatsDTO _incrementStat(StatsDTO stats, String statKey) {
    switch (statKey) {
      case "threePointers":
        return stats.copyWith(threePointers: stats.threePointers + 1);
      case "twoPointers":
        return stats.copyWith(twoPointers: stats.twoPointers + 1);
      case "onePointers":
        return stats.copyWith(onePointers: stats.onePointers + 1);
      case "missedThreePointers":
        return stats.copyWith(
          missedThreePointers: stats.missedThreePointers + 1,
        );
      case "missedTwoPointers":
        return stats.copyWith(missedTwoPointers: stats.missedTwoPointers + 1);
      case "missedOnePointers":
        return stats.copyWith(missedOnePointers: stats.missedOnePointers + 1);
      case "steals":
        return stats.copyWith(steals: stats.steals + 1);
      case "turnovers":
        return stats.copyWith(turnovers: stats.turnovers + 1);
      case "blocks":
        return stats.copyWith(blocks: stats.blocks + 1);
      case "assists":
        return stats.copyWith(assists: stats.assists + 1);
      case "offensiveRebounds":
        return stats.copyWith(offensiveRebounds: stats.offensiveRebounds + 1);
      case "defensiveRebounds":
        return stats.copyWith(defensiveRebounds: stats.defensiveRebounds + 1);
      case "fouls":
        return stats.copyWith(fouls: stats.fouls + 1);
      default:
        return stats;
    }
  }

  @override
  void dispose() {
    _checkpoint?.cancel();
    _courtClock.stop();
    WidgetsBinding.instance.removeObserver(this);
    _team1ScrollController.dispose();
    _team2ScrollController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_clockPaused && !_finishing && !_discarded) _courtClock.start();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _courtClock.stop();
      _commitCourtTime();
      unawaited(_saveMatchProgress(isFinished: false));
    }
  }

  Future<void> _saveMatchProgress({required bool isFinished}) {
    if (_finishing || _discarded) return _pendingSave;
    if (isFinished) {
      setState(() => _finishing = true);
      _courtClock.stop();
    }
    _commitCourtTime();
    final players = [...widget.startersTeam1, ...widget.startersTeam2];
    for (final player in players) {
      playerStats.putIfAbsent(player.idPlayer!, () => _emptyStats(player));
    }
    final stats = playerStats.values
        .map(
          (stat) => stat.copyWith(
            courtSeconds:
                stat.courtSeconds +
                (_courtMilliseconds[stat.playerId] ?? 0) ~/ 1000,
          ),
        )
        .toList();
    final scoreOne = teamOneScore;
    final scoreTwo = teamTwoScore;
    final startersOne = List<PlayerDTO>.of(widget.startersTeam1);
    final startersTwo = List<PlayerDTO>.of(widget.startersTeam2);
    final actions = [...team1Actions, ...team2Actions];
    _pendingSave = _pendingSave.then((_) async {
      if (_discarded) return;
      try {
        final id = await _matchController.saveOrUpdateMatch(
          MatchDTO(
            idMatch: currentMatchId,
            matchDate: DateTime.now().toIso8601String().split('T').first,
            teamOneScore: scoreOne,
            teamTwoScore: scoreTwo,
            teamOne: widget.team1,
            teamTwo: widget.team2,
            startersTeam1: startersOne,
            startersTeam2: startersTwo,
            gameMode: widget.gameMode,
            stats: stats,
            actions: actions,
            location: _matchLocation,
            finished: isFinished,
          ),
        );
        if (id == null)
          throw StateError(
            context.l('Match unavailable', 'Partida indisponível'),
          );
        currentMatchId = id;
        if (!mounted || !isFinished) return;
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
        final navigation = Navigator.of(context);
        unawaited(
          navigation.pushAndRemoveUntil<void>(
            MaterialPageRoute(builder: (_) => const MainScreen(initialTab: 2)),
            (_) => false,
          ),
        );
        unawaited(
          navigation.push<void>(
            MaterialPageRoute(builder: (_) => StatsScreen(matchId: id)),
          ),
        );
      } catch (error, stack) {
        Telemetry.instance.recordError(error, stack);
        if (!mounted) return;
        if (isFinished) {
          setState(() => _finishing = false);
          if (!_clockPaused) _courtClock.start();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l(
                'Could not save the match.',
                'Não foi possível salvar a partida.',
              ),
            ),
          ),
        );
      }
    });
    return _pendingSave;
  }

  StatsDTO _emptyStats(PlayerDTO player) => StatsDTO(
    playerId: player.idPlayer,
    playerJersey: player.jerseyNumber,
    teamName: player.teamId == widget.team1.id
        ? widget.team1.teamName
        : widget.team2.teamName,
    threePointers: 0,
    twoPointers: 0,
    onePointers: 0,
    missedThreePointers: 0,
    missedTwoPointers: 0,
    missedOnePointers: 0,
    steals: 0,
    turnovers: 0,
    blocks: 0,
    assists: 0,
    offensiveRebounds: 0,
    defensiveRebounds: 0,
    fouls: 0,
  );

  void updatePoints(int teamNumber, int points) {
    setState(() {
      if (selectedTeam != null) {
        if (selectedTeam!.id == widget.team1.id) {
          teamOneScore += points;
        } else if (selectedTeam!.id == widget.team2.id) {
          teamTwoScore += points;
        }
        Telemetry.instance.logEvent(
          name: 'score_updated',
          parameters: {
            'team': teamNumber,
            'points': points,
            'team1_score': teamOneScore,
            'team2_score': teamTwoScore,
          },
        );
      } else {
        debugPrint("Error: No team selected for scoring.");
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Select a player before recording points.',
            'Selecione um jogador antes de registrar pontos.',
          ),
          backgroundColor: Colors.orange.shade700,
          textColor: Colors.white,
          icon: Icons.warning_amber_rounded,
          duration: const Duration(seconds: 3),
        );
      }
    });
  }

  void _addActionToPlayer(String statKey) {
    final home = selectedTeam!.id == widget.team1.id;
    final actions = home ? team1Actions : team2Actions;
    final scroll = home ? _team1ScrollController : _team2ScrollController;
    setState(
      () => actions.insert(
        0,
        MatchAction(
          side: home ? 1 : 2,
          stat: statKey,
          player: abbreviatePlayerName(selectedPlayer!.playerName),
        ),
      ),
    );
    if (scroll.hasClients) {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    unawaited(_saveMatchProgress(isFinished: false));
  }

  void _performSubstitution(PlayerDTO enteringPlayer) {
    _commitCourtTime();
    playerStats.putIfAbsent(
      enteringPlayer.idPlayer!,
      () => _emptyStats(enteringPlayer),
    );
    Telemetry.instance.logEvent(
      name: 'substitution_performed',
      parameters: {
        'entering_player_id': enteringPlayer.idPlayer,
        'leaving_player_id': selectedPlayer!.idPlayer,
      },
    );
    setState(() {
      if (selectedTeam != null && selectedPlayer != null) {
        final List<PlayerDTO> currentStarters =
            selectedTeam!.id == widget.team1.id
            ? widget.startersTeam1
            : widget.startersTeam2;

        final index = currentStarters.indexWhere(
          (p) => p.idPlayer == selectedPlayer!.idPlayer,
        );

        if (index != -1) {
          currentStarters[index] = enteringPlayer;
        }
      }
      selectedPlayer = null;
      selectedTeam = null;
    });

    unawaited(_saveMatchProgress(isFinished: false));
    PersistentSnackbar.show(
      context: context,
      message: context.l(
        '${enteringPlayer.playerName} entered the court.',
        '${enteringPlayer.playerName} entrou em quadra!',
      ),
      backgroundColor: Colors.blueGrey.shade700,
      textColor: Colors.white,
    );
  }

  Widget _substitutionButton({
    required BuildContext context,
    required TeamDTO currentTeam,
  }) {
    return GestureDetector(
      onTap: () async {
        if (selectedPlayer == null) {
          PersistentSnackbar.show(
            context: context,
            message: context.l(
              'Select a player to substitute.',
              'Selecione o jogador que vai sair.',
            ),
            backgroundColor: Colors.blueGrey.shade700,
            textColor: Colors.white,
            icon: Icons.info_outline,
            duration: const Duration(seconds: 2),
          );
          return;
        }

        Telemetry.instance.logEvent(
          name: 'substitution_button_tapped',
          parameters: {'team_id': currentTeam.id},
        );

        final List<PlayerDTO> players = await _playerController
            .fetchPlayersByTeamId(currentTeam.id!);

        if (players.isNotEmpty) {
          showModalBottomSheet(
            context: context,
            backgroundColor: ScoutColors.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (_) {
              return ListView.builder(
                itemCount: players.length,
                itemBuilder: (ctx, index) {
                  final player = players[index];
                  final currentStarters = selectedTeam!.id == widget.team1.id
                      ? widget.startersTeam1
                      : widget.startersTeam2;
                  if (currentStarters.any(
                    (p) => p.idPlayer == player.idPlayer,
                  )) {
                    return const SizedBox.shrink();
                  }

                  return ListTile(
                    title: Text(
                      player.jerseyNumber,
                      style: const TextStyle(color: Colors.white),
                    ),
                    subtitle: Text(
                      player.playerName,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      _performSubstitution(player);
                    },
                  );
                },
              );
            },
          );
        } else {
          PersistentSnackbar.show(
            context: context,
            message: context.l(
              'This team has no substitutes available.',
              'Este time não tem reservas disponíveis.',
            ),
            backgroundColor: Colors.blueGrey.shade700,
            textColor: Colors.white,
            icon: Icons.info_outline,
          );
          Telemetry.instance.logEvent(
            name: 'substitution_fetch_players_failed',
            parameters: {
              'team_id': currentTeam.id,
              'reason': 'no_players_available',
            },
          );
        }
      },
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          image: const DecorationImage(
            image: AssetImage('assets/images/SubstitutionActionIcon.png'),
            fit: BoxFit.cover,
          ),
          border: Border.all(color: Colors.yellow, width: 1),
        ),
      ),
    );
  }

  Widget _scoreButton(String statKey, int points) {
    return GestureDetector(
      key: ValueKey('score-$points'),
      onTap: () {
        if (selectedPlayer != null && selectedTeam != null) {
          updateStat(selectedPlayer!.idPlayer!, statKey);
          updatePoints(selectedTeam!.id!, points);
          _addActionToPlayer(statKey);
        } else {
          PersistentSnackbar.show(
            context: context,
            message: context.l(
              'Select a player first.',
              'Selecione um jogador primeiro.',
            ),
            backgroundColor: Colors.blueGrey.shade700,
            textColor: Colors.white,
            icon: Icons.info_outline,
            duration: const Duration(seconds: 2),
          );
          Telemetry.instance.logEvent(
            name: 'score_button_failed',
            parameters: {'reason': 'no_player_selected'},
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _statColor(statKey), width: 1),
          image: DecorationImage(
            image: AssetImage(
              'assets/images/${_statActions[statKey]!.icon}.png',
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton(String statKey) {
    return GestureDetector(
      onTap: () {
        if (selectedPlayer != null && selectedTeam != null) {
          updateStat(selectedPlayer!.idPlayer!, statKey);
          _addActionToPlayer(statKey);
        } else {
          PersistentSnackbar.show(
            context: context,
            message: context.l(
              'Select a player first.',
              'Selecione um jogador primeiro.',
            ),
            backgroundColor: Colors.blueGrey.shade700,
            textColor: Colors.white,
            icon: Icons.info_outline,
            duration: const Duration(seconds: 2),
          );
          Telemetry.instance.logEvent(
            name: 'action_button_failed',
            parameters: {'reason': 'no_player_selected'},
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _statColor(statKey), width: 1),
          image: DecorationImage(
            image: AssetImage(
              'assets/images/${_statActions[statKey]!.icon}.png',
            ),
          ),
        ),
      ),
    );
  }

  Widget _optionsButton() => IconButton(
    tooltip: context.l('Options', 'Opções'),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(),
    onPressed: _showExtraMenu,
    icon: const Icon(Icons.more_horiz),
  );

  void _showExtraMenu() {
    Telemetry.instance.logEvent(name: 'extra_menu_opened');
    showModalBottomSheet(
      context: context,
      backgroundColor: ScoutColors.surface,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext context) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.menu_book, color: Colors.white),
                  title: Text(
                    context.l('Legend', 'Legenda'),
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Telemetry.instance.logEvent(
                      name: 'legend_menu_item_clicked',
                    );
                    Navigator.pop(context);
                    showDialog(
                      context: this.context,
                      builder: (context) => AlertDialog(
                        title: Text(context.l('Legend', 'Legenda')),
                        scrollable: true,
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final entry in _statActions.entries)
                              ListTile(
                                leading: Image.asset(
                                  'assets/images/${entry.value.icon}.png',
                                  width: 30,
                                  height: 30,
                                ),
                                title: Text(_statLabel(entry.key)),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: Icon(
                    _clockPaused ? Icons.play_arrow : Icons.pause,
                    color: Colors.white,
                  ),
                  title: Text(
                    _clockPaused
                        ? context.l(
                            'Resume court timer',
                            'Retomar tempo de quadra',
                          )
                        : context.l(
                            'Pause court timer',
                            'Pausar tempo de quadra',
                          ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _toggleClock();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.flag, color: Colors.white),
                  title: Text(
                    context.l('Finish match', 'Finalizar partida'),
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Telemetry.instance.logEvent(
                      name: 'finish_match_menu_item_clicked',
                    );
                    Navigator.pop(context);
                    _saveMatchProgress(isFinished: true);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.exit_to_app, color: Colors.red),
                  title: Text(
                    context.l('Discard match', 'Descartar partida'),
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Telemetry.instance.logEvent(
                      name: 'exit_without_saving_menu_item_clicked',
                    );
                    Navigator.pop(context);
                    showDialog(
                      context: this.context,
                      builder: (BuildContext context) {
                        return AlertDialog(
                          title: Text(
                            context.l('Are you sure?', 'Tem certeza?'),
                          ),
                          content: Text(
                            context.l(
                              'The score and plays for this match will be discarded.',
                              'O placar e os lances desta partida serão descartados.',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () {
                                Telemetry.instance.logEvent(
                                  name: 'exit_without_saving_canceled',
                                );
                                Navigator.pop(context);
                              },
                              child: Text(
                                context.l('Cancel', 'Cancelar'),
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                Telemetry.instance.logEvent(
                                  name: 'exit_without_saving_confirmed',
                                );
                                Navigator.pop(context);
                                _discarded = true;
                                await _pendingSave;
                                final id = currentMatchId;
                                if (id != null)
                                  await _matchController.deleteMatch(id);
                                if (!mounted) return;
                                SystemChrome.setEnabledSystemUIMode(
                                  SystemUiMode.edgeToEdge,
                                );
                                Navigator.pushAndRemoveUntil(
                                  this.context,
                                  MaterialPageRoute(
                                    builder: (context) => MainScreen(),
                                  ),
                                  (Route<dynamic> route) => false,
                                );
                              },
                              child: Text(
                                context.l('Exit', 'Sair'),
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeRight,
      DeviceOrientation.landscapeLeft,
    ]);

    return LayoutBuilder(
      builder: (context, constraints) {
        Widget buildActionCenter() {
          return Container(
            color: ScoutColors.background,
            child: Column(
              children: [
                SizedBox(
                  height: 44,
                  child: Center(
                    child: Text(
                      "$teamOneScore × $teamTwoScore",
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, grid) => GridView.count(
                      crossAxisCount: 3,
                      crossAxisSpacing: 4,
                      mainAxisSpacing: 4,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      mainAxisExtent: ((grid.maxHeight - 16) / 5).clamp(
                        40.0,
                        82.0,
                      ),
                      children: [
                        _scoreButton('onePointers', 1),
                        _scoreButton('twoPointers', 2),
                        _scoreButton('threePointers', 3),
                        for (final key in _statActions.keys.skip(3))
                          _actionButton(key),
                        _optionsButton(),
                        _substitutionButton(
                          context: context,
                          currentTeam: selectedTeam?.id == widget.team1.id
                              ? widget.team1
                              : widget.team2,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        Widget buildActionList(
          List<MatchAction> actions,
          ScrollController controller,
        ) {
          return Expanded(
            flex: 5,
            child: Container(
              color: ScoutColors.recessed,
              child: ListView.builder(
                controller: controller,
                padding: EdgeInsets.zero,
                itemCount: actions.length,
                itemBuilder: (context, index) {
                  final action = actions[index];
                  final color = _statColor(action.stat);
                  final label = _statLabel(action.stat);
                  return Card(
                    margin: const EdgeInsets.fromLTRB(4, 3, 4, 3),
                    color: ScoutColors.surface,
                    clipBehavior: Clip.antiAlias,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: color, width: 3),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Column(
                          children: [
                            Image.asset(
                              'assets/images/${_statActions[action.stat]!.icon}.png',
                              width: 20,
                              height: 20,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              action.player,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: ScoutColors.text,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            Text(
                              action.count > 1
                                  ? '$label ×${action.count}'
                                  : label,
                              style: const TextStyle(
                                fontSize: 11,
                                color: ScoutColors.muted,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        }

        Widget buildPlayers(List<PlayerDTO> starters, TeamDTO team) {
          return Expanded(
            flex: 4,
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              itemCount: starters.length,
              itemBuilder: (context, index) {
                final player = starters[index];
                final selected =
                    selectedPlayer?.idPlayer == player.idPlayer &&
                    selectedTeam?.id == team.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Material(
                    color: selected ? ScoutColors.accent : ScoutColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() {
                        selectedPlayer = player;
                        selectedTeam = team;
                      }),
                      child: SizedBox(
                        height: 46,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              player.jerseyNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected
                                    ? ScoutColors.onAccent
                                    : ScoutColors.text,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }

        Widget buildTeamColumn(
          TeamDTO team,
          List<PlayerDTO> starters,
          List<MatchAction> actions,
          ScrollController controller,
          int teamNumber,
        ) {
          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8.0),
                color: ScoutColors.background,
                child: Text(
                  team.abbreviation,
                  style: const TextStyle(
                    color: ScoutColors.accent,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              Expanded(
                child: Row(
                  children: teamNumber == 1
                      ? [
                          buildPlayers(starters, team),
                          buildActionList(actions, controller),
                        ]
                      : [
                          buildActionList(actions, controller),
                          buildPlayers(starters, team),
                        ],
                ),
              ),
            ],
          );
        }

        return PopScope(
          canPop: false,
          onPopInvoked: (didPop) async {
            if (didPop) return;
            if (!_finishing) _showExtraMenu();
          },
          child: ScoutScaffold(
            body: _finishing
                ? const Center(child: CircularProgressIndicator())
                : SafeArea(
                    child: OrientationBuilder(
                      builder: (context, orientation) {
                        final isLandscape =
                            orientation == Orientation.landscape;

                        if (isLandscape) {
                          return Row(
                            children: [
                              Expanded(
                                child: buildTeamColumn(
                                  widget.team1,
                                  widget.startersTeam1,
                                  team1Actions,
                                  _team1ScrollController,
                                  1,
                                ),
                              ),
                              Expanded(flex: 1, child: buildActionCenter()),
                              Expanded(
                                child: buildTeamColumn(
                                  widget.team2,
                                  widget.startersTeam2,
                                  team2Actions,
                                  _team2ScrollController,
                                  2,
                                ),
                              ),
                            ],
                          );
                        } else {
                          return Center(
                            child: Text(
                              context.l(
                                'Rotate your device to record the match.',
                                'Gire o dispositivo para registrar a partida.',
                              ),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(color: ScoutColors.accent),
                              textAlign: TextAlign.center,
                            ),
                          );
                        }
                      },
                    ),
                  ),
          ),
        );
      },
    );
  }
}
