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
import 'package:orange_scout/controller/location_controller.dart';
import 'package:orange_scout/controller/match_controller.dart';
import 'package:orange_scout/controller/player_controller.dart';
import 'package:orange_scout/util/persistent_snackbar.dart';

import 'mainScreen.dart';
import 'statScreen.dart';

class GameScreen extends StatefulWidget {
  final TeamDTO team1;
  final TeamDTO team2;
  final List<PlayerDTO> startersTeam1;
  final List<PlayerDTO> startersTeam2;
  final String gameMode;
  final List<StatsDTO> initialPlayerStats;
  final int userId;
  final int? matchId; // Nullable for new matches
  final int teamOneScore;
  final int teamTwoScore;

  const GameScreen({
    super.key,
    required this.team1,
    required this.team2,
    required this.startersTeam1,
    required this.startersTeam2,
    required this.gameMode,
    required this.initialPlayerStats,
    required this.userId,
    this.matchId,
    required this.teamOneScore,
    required this.teamTwoScore,
  });

  @override
  _GameScreenState createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  final LocationController _locationController = LocationController();
  final MatchController _matchController = MatchController();
  final PlayerController _playerController = PlayerController();

  final ScrollController _team1ScrollController = ScrollController();
  final ScrollController _team2ScrollController = ScrollController();

  List<String> team1Actions = [];
  List<String> team2Actions = [];

  PlayerDTO? selectedPlayer;
  TeamDTO? selectedTeam;
  Map<int, StatsDTO> playerStats = {}; // Map player ID to StatsDTO
  Future<void> _pendingSave = Future.value();
  final Stopwatch _courtClock = Stopwatch();
  final Map<int, int> _courtMilliseconds = {};
  Timer? _checkpoint;
  bool _finishing = false;
  bool _leaving = false;
  bool _lastSaveSucceeded = false;
  bool _discarded = false;
  bool _clockPaused = false;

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
    _courtClock.start();
    _checkpoint = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _saveMatchProgress(isFinished: false),
    );
    unawaited(_saveMatchProgress(isFinished: false));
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

  Color getBorderColor(String actionType) {
    if (actionType.contains("Point") && !actionType.contains("Missed")) {
      return Colors.green;
    } else if (actionType.contains("Missed") ||
        actionType.contains("Turnover") ||
        actionType.contains("Foul")) {
      return Colors.red;
    } else {
      return Colors.yellow;
    }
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
    scheduleMicrotask(() => _saveMatchProgress(isFinished: false));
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
      if (!_clockPaused && !_finishing && !_discarded && !_leaving)
        _courtClock.start();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _courtClock.stop();
      _commitCourtTime();
      unawaited(_saveMatchProgress(isFinished: false));
    }
  }

  Future<bool> _saveBeforeNavigation() async {
    if (_finishing || _discarded || _leaving) return false;
    setState(() => _leaving = true);
    _courtClock.stop();
    await _saveMatchProgress(isFinished: false);
    if (!mounted) return false;
    if (_lastSaveSucceeded) return true;
    setState(() => _leaving = false);
    if (!_clockPaused) _courtClock.start();
    return false;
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
    _pendingSave = _pendingSave.then((_) async {
      if (_discarded) return;
      LocationDTO? location;
      if (isFinished) {
        try {
          location = await _locationController.getCurrentLocationData();
        } catch (_) {
          // Finishing a match never requires location access.
        }
      }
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
            location: location,
            finished: isFinished,
          ),
        );
        if (id == null) throw StateError('Partida indisponível');
        currentMatchId = id;
        _lastSaveSucceeded = true;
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
        _lastSaveSucceeded = false;
        Telemetry.instance.recordError(error, stack);
        if (!mounted) return;
        if (isFinished) {
          setState(() => _finishing = false);
          if (!_clockPaused) _courtClock.start();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível salvar a partida.')),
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
          message: 'Please, select a player and its team to score!',
          backgroundColor: Colors.orange.shade700,
          textColor: Colors.white,
          icon: Icons.warning_amber_rounded,
          duration: const Duration(seconds: 3),
        );
      }
    });
  }

  void addActionToPlayer(String actionDescription) {
    setState(() {
      if (selectedPlayer != null && selectedTeam != null) {
        final displayString =
            "$actionDescription\n${selectedPlayer!.jerseyNumber}";
        if (selectedTeam!.id == widget.team1.id) {
          team1Actions.insert(0, displayString);
          if (_team1ScrollController.hasClients)
            _team1ScrollController.animateTo(
              0.0,
              duration: Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
        } else if (selectedTeam!.id == widget.team2.id) {
          team2Actions.insert(0, displayString);
          if (_team2ScrollController.hasClients)
            _team2ScrollController.animateTo(
              0.0,
              duration: Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
        }
      } else {
        PersistentSnackbar.show(
          context: context,
          message: 'Please, first select a player!',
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
    });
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
      message: '${enteringPlayer.playerName} entrou em quadra!',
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
            message: 'Selecione o jogador que vai sair.',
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
            message: 'Este time não tem reservas disponíveis.',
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

  Widget _scoreButton(String imagePath, String statKey, int points) {
    return GestureDetector(
      key: ValueKey('score-$points'),
      onTap: () {
        if (selectedPlayer != null && selectedTeam != null) {
          updateStat(selectedPlayer!.idPlayer!, statKey);
          updatePoints(selectedTeam!.id!, points);
          addActionToPlayer("${points} Point Made");
        } else {
          PersistentSnackbar.show(
            context: context,
            message: 'Selecione um jogador primeiro.',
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
          border: Border.all(color: getBorderColor(statKey), width: 1),
          image: DecorationImage(image: AssetImage(imagePath)),
        ),
      ),
    );
  }

  Widget _actionButton(
    String imagePath,
    String statKey,
    String actionDescription,
  ) {
    return GestureDetector(
      onTap: () {
        if (selectedPlayer != null && selectedTeam != null) {
          updateStat(selectedPlayer!.idPlayer!, statKey);
          addActionToPlayer(actionDescription);
        } else {
          PersistentSnackbar.show(
            context: context,
            message: 'Selecione um jogador primeiro.',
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
          border: Border.all(color: getBorderColor(statKey), width: 1),
          image: DecorationImage(image: AssetImage(imagePath)),
        ),
      ),
    );
  }

  Widget _optionsButton(String imagePath, VoidCallback onPressed) {
    return GestureDetector(
      onTap: onPressed,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.rectangle,
          image: DecorationImage(image: AssetImage(imagePath)),
        ),
      ),
    );
  }

  void _showExtraMenu() {
    Telemetry.instance.logEvent(name: 'extra_menu_opened');
    showModalBottomSheet(
      context: context,
      backgroundColor: ScoutColors.surface,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.menu_book, color: Colors.white),
                title: const Text(
                  "Legend",
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Telemetry.instance.logEvent(name: 'legend_menu_item_clicked');
                  Navigator.pop(context);
                  showDialog(
                    context: context,
                    builder: (_) => Dialog(
                      backgroundColor: ScoutColors.surface,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        child: Image.asset(
                          'assets/images/LegendsImage.png',
                          fit: BoxFit.contain,
                        ),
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
                      ? 'Retomar tempo de quadra'
                      : 'Pausar tempo de quadra',
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _toggleClock();
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag, color: Colors.white),
                title: const Text(
                  "Finalizar partida",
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
                title: const Text(
                  "Descartar partida",
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Telemetry.instance.logEvent(
                    name: 'exit_without_saving_menu_item_clicked',
                  );
                  Navigator.pop(context);
                  showDialog(
                    context: context,
                    builder: (BuildContext context) {
                      return AlertDialog(
                        title: const Text("Are you sure?"),
                        content: const Text(
                          "O placar e os lances desta partida serão descartados.",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Telemetry.instance.logEvent(
                                name: 'exit_without_saving_canceled',
                              );
                              Navigator.pop(context);
                            },
                            child: const Text(
                              "Cancel",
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
                                context,
                                MaterialPageRoute(
                                  builder: (context) => MainScreen(),
                                ),
                                (Route<dynamic> route) => false,
                              );
                            },
                            child: const Text(
                              "Exit",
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
                        _scoreButton(
                          'assets/images/1PointActionIcon.png',
                          "onePointers",
                          1,
                        ),
                        _scoreButton(
                          'assets/images/2PointActionIcon.png',
                          "twoPointers",
                          2,
                        ),
                        _scoreButton(
                          'assets/images/3PointActionIcon.png',
                          "threePointers",
                          3,
                        ),
                        _actionButton(
                          'assets/images/1PointMissedActionIcon.png',
                          "missedOnePointers",
                          "1 Ponto Perdido",
                        ),
                        _actionButton(
                          'assets/images/2PointMissedActionIcon.png',
                          "missedTwoPointers",
                          "2 Pontos Perdidos",
                        ),
                        _actionButton(
                          'assets/images/3PointMissedActionIcon.png',
                          "missedThreePointers",
                          "3 Pontos Perdidos",
                        ),
                        _actionButton(
                          'assets/images/AssistActionIcon.png',
                          "assists",
                          "Assistência",
                        ),
                        _actionButton(
                          'assets/images/BlockActionIcon.png',
                          "blocks",
                          "Toco",
                        ),
                        _actionButton(
                          'assets/images/StealActionIcon.png',
                          "steals",
                          "Roubada",
                        ),
                        _actionButton(
                          'assets/images/OffensiveReboundActionIcon.png',
                          "offensiveRebounds",
                          "R. Ofensivo",
                        ),
                        _actionButton(
                          'assets/images/DefensiveReboundActionIcon.png',
                          "defensiveRebounds",
                          "R. Defensivo",
                        ),
                        _actionButton(
                          'assets/images/TurnOverActionIcon.png',
                          "turnovers",
                          "Turnover",
                        ),
                        _actionButton(
                          'assets/images/FoulActionIcon.png',
                          "fouls",
                          "Falta",
                        ),
                        _optionsButton(
                          'assets/images/OptionsIcon.png',
                          _showExtraMenu,
                        ),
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
          List<String> actions,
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
                  String action = actions[index];
                  Color borderColor = getBorderColor(action.split('\n')[0]);

                  return Container(
                    margin: const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 10,
                    ),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: ScoutColors.recessed,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: ScoutColors.border),
                    ),
                    child: Center(
                      child: Text(
                        action,
                        style: TextStyle(
                          fontSize: 14,
                          color: borderColor,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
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
          List<String> actions,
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
            if (!_finishing && !_leaving) _showExtraMenu();
          },
          child: ScoutScaffold(
            tab: ScoutTab.modes,
            beforeTabChange: _saveBeforeNavigation,
            body: _finishing || _leaving
                ? const Center(child: CircularProgressIndicator())
                : SafeArea(
                    bottom: false,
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
                              'Gire o dispositivo para registrar a partida.',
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
