import '../controller/location_controller.dart';
import 'app_language.dart';
import 'scout_theme.dart';
import 'scout_scaffold.dart';
import '../data/telemetry.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Import your DTOs
import 'package:orange_scout/dto/team_dto.dart';
import 'package:orange_scout/dto/player_dto.dart';
import 'package:orange_scout/dto/stats_dto.dart';

// Import your controllers
import 'package:orange_scout/controller/team_controller.dart';
import 'package:orange_scout/controller/player_controller.dart';

// Import your utility
import 'package:orange_scout/util/persistent_snackbar.dart';

// Import your views
import 'package:orange_scout/view/gameScreen.dart';
import 'package:orange_scout/view/teamsScreen.dart';

class SelectTeamsNStarters extends StatefulWidget {
  final String gameMode;

  const SelectTeamsNStarters({super.key, required this.gameMode});

  @override
  _SelectTeamsNStartersState createState() => _SelectTeamsNStartersState();
}

class _SelectTeamsNStartersState extends State<SelectTeamsNStarters> {
  List<TeamDTO> teams = [];
  int team1Index = 0;
  int team2Index = 1;
  List<PlayerDTO> playersTeam1 = [];
  List<PlayerDTO> playersTeam2 = [];
  List<PlayerDTO> selectedPlayersTeam1 = [];
  List<PlayerDTO> selectedPlayersTeam2 = [];

  final TeamController _teamController = TeamController();
  final PlayerController _playerController = PlayerController();

  @override
  void initState() {
    super.initState();
    _setPortraitOrientation(); // Set orientation early
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Telemetry.instance.logScreenView(
        screenName: 'SelectTeamsNStartersScreen',
        screenClass: 'SelectTeamsNStartersState',
        parameters: {'game_mode': widget.gameMode},
      );
      _fetchTeamsAndPlayers();
    });
  }

  // Ensures portrait orientation
  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  /// Fetches teams and players from the backend.
  /// Handles initial loading and error states.
  Future<void> _fetchTeamsAndPlayers() async {
    Telemetry.instance.logEvent(name: 'fetch_teams_and_players_attempt');

    // FIX: Show loading snackbar here as this method is now called *after* postFrameCallback
    PersistentSnackbar.show(
      context: context,
      message: context.l(
        'Loading teams and players…',
        'Carregando times e jogadores…',
      ),
      backgroundColor: Colors.blueGrey.shade700,
      textColor: Colors.white,
      icon: Icons.hourglass_empty,
      duration: const Duration(seconds: 5), // Make it visible while loading
    );

    try {
      final fetchedTeams = await _teamController.fetchUserTeams();
      setState(() {
        teams = fetchedTeams;
      });

      if (teams.length < 2) {
        if (mounted) {
          PersistentSnackbar.show(
            context: context,
            message: context.l(
              'You need at least two teams to start a match.',
              'Cadastre pelo menos dois times para iniciar a partida.',
            ),
            actionLabel: context.l('Create teams', 'Cadastrar times'),
            onActionPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const TeamsScreen()),
              );
            },
            backgroundColor: Colors.red.shade700,
            textColor: Colors.white,
            icon: Icons.error_outline,
            duration: const Duration(seconds: 5),
          );
        }
        Telemetry.instance.logEvent(name: 'not_enough_teams_for_game');
        Navigator.pop(context); // Go back to previous screen
        return;
      }

      if (team1Index == team2Index && teams.length > 1) {
        setState(() {
          team2Index = (team1Index + 1) % teams.length;
        });
      }

      await _fetchPlayersForSelectedTeam(teams[team1Index].id!, isTeam1: true);
      await _fetchPlayersForSelectedTeam(teams[team2Index].id!, isTeam1: false);
      PersistentSnackbar.hide(context); // Hide loading snackbar
    } catch (e, s) {
      Telemetry.instance.recordError(
        e,
        s,
        reason: 'Error fetching teams and players for game setup',
      );
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Could not load teams and players. Try again.',
            'Não foi possível carregar times e jogadores. Tente novamente.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
          duration: const Duration(seconds: 5),
        );
        Navigator.pop(context); // Go back on critical error
      }
    }
  }

  /// Fetches players for a given team ID from the backend.
  Future<void> _fetchPlayersForSelectedTeam(
    int teamId, {
    required bool isTeam1,
  }) async {
    List<PlayerDTO> players = await _playerController.fetchPlayersByTeamId(
      teamId,
    );
    setState(() {
      if (isTeam1) {
        playersTeam1 = players;
        selectedPlayersTeam1 = players
            .take(_getRequiredPlayersCount())
            .toList();
      } else {
        playersTeam2 = players;
        selectedPlayersTeam2 = players
            .take(_getRequiredPlayersCount())
            .toList();
      }
    });

    if (players.length < _getRequiredPlayersCount() && mounted) {
      PersistentSnackbar.show(
        context: context,
        message: context.l(
          '${teams[isTeam1 ? team1Index : team2Index].abbreviation} needs more players for ${widget.gameMode}.',
          '${teams[isTeam1 ? team1Index : team2Index].abbreviation} precisa de mais jogadores para ${widget.gameMode}.',
        ),
        backgroundColor: Colors.orange.shade700,
        textColor: Colors.white,
        icon: Icons.warning_amber_rounded,
        duration: const Duration(seconds: 5),
      );
    }
  }

  /// Determines the number of players required based on game mode.
  int _getRequiredPlayersCount() {
    switch (widget.gameMode) {
      case "5x5":
        return 5;
      case "3x3":
        return 3;
      case "1x1":
        return 1;
      default:
        return 5;
    }
  }

  /// Starts the game, navigating to GameScreen.
  bool _starting = false;

  Future<void> _startGame() async {
    if (_starting) return;
    Telemetry.instance.logEvent(
      name: 'start_game_button_pressed',
      parameters: {'game_mode': widget.gameMode},
    );

    final requiredPlayers = _getRequiredPlayersCount();
    if (selectedPlayersTeam1.length < requiredPlayers ||
        selectedPlayersTeam2.length < requiredPlayers) {
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Select enough players for both teams.',
            'Selecione a quantidade de jogadores para os dois times.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
          duration: const Duration(seconds: 3),
        );
      }
      Telemetry.instance.logEvent(
        name: 'start_game_failed',
        parameters: {'reason': 'not_enough_players_selected'},
      );
      return;
    }

    setState(() => _starting = true);
    final locations = LocationController();
    final allowed = await locations.requestMatchPermission();
    if (!mounted) return;
    final matchLocation = allowed ? locations.getCurrentLocationData() : null;
    final List<StatsDTO> initialStatsForGameScreen = [];

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => GameScreen(
          userId: 0,
          matchLocation: matchLocation,
          matchId: null,
          teamOneScore: 0,
          teamTwoScore: 0,
          team1: teams[team1Index],
          team2: teams[team2Index],
          startersTeam1: selectedPlayersTeam1,
          startersTeam2: selectedPlayersTeam2,
          gameMode: widget.gameMode,
          initialPlayerStats: initialStatsForGameScreen,
        ),
      ),
    );
    Telemetry.instance.logEvent(
      name: 'game_started_successfully',
      parameters: {'game_mode': widget.gameMode},
    );
  }

  /// Shows a modal bottom sheet for player selection.
  void _showPlayerSelectionDialog(
    int slotIndex,
    bool isTeam1,
    List<PlayerDTO> availablePlayers,
  ) {
    Telemetry.instance.logEvent(
      name: 'player_selection_dialog_opened',
      parameters: {
        'team_side': isTeam1 ? 'team1' : 'team2',
        'player_index': slotIndex,
      },
    );

    final List<PlayerDTO> currentSelectedPlayers = isTeam1
        ? selectedPlayersTeam1
        : selectedPlayersTeam2;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: ScoutColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 15.0,
                spreadRadius: 3.0,
              ),
            ],
          ),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 4,
                width: 40,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white54,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                context.l('Select a player', 'Selecione um jogador'),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: ScoutColors.accent,
                ),
              ),
              const Divider(color: Colors.white38, height: 24),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: availablePlayers.length,
                  itemBuilder: (context, i) {
                    final player = availablePlayers[i];
                    final bool isAlreadySelected = currentSelectedPlayers
                        .contains(player);

                    return Card(
                      color: Colors.white.withOpacity(0.08),
                      margin: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 0,
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: isAlreadySelected
                              ? Colors.grey
                              : ScoutColors.accent,
                          child: Text(
                            player.jerseyNumber,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          player.playerName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        subtitle: Text(
                          context.l(
                            'Jersey ${player.jerseyNumber}',
                            'Camisa ${player.jerseyNumber}',
                          ),
                          style: const TextStyle(color: Colors.white70),
                        ),
                        trailing: isAlreadySelected
                            ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                            : null,
                        onTap: isAlreadySelected
                            ? null
                            : () {
                                setState(() {
                                  if (isTeam1) {
                                    selectedPlayersTeam1[slotIndex] = player;
                                  } else {
                                    selectedPlayersTeam2[slotIndex] = player;
                                  }
                                });
                                Telemetry.instance.logEvent(
                                  name: 'player_selected_in_dialog',
                                  parameters: {
                                    'team_side': isTeam1 ? 'team1' : 'team2',
                                    'player_index_slot': slotIndex,
                                    'player_id': player.idPlayer,
                                    'player_name': player.playerName,
                                  },
                                );
                                Navigator.pop(context);
                              },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Telemetry.instance.logEvent(
                      name: 'player_selection_dialog_canceled',
                    );
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ScoutColors.surface,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    context.l('Cancel', 'Cancelar'),
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Handles changing the selected team.
  void _changeTeam(bool isNext, bool isTeam1) {
    Telemetry.instance.logEvent(
      name: 'change_team_button_pressed',
      parameters: {
        'direction': isNext ? 'next' : 'previous',
        'team_side': isTeam1 ? 'team1' : 'team2',
      },
    );
    setState(() {
      int newIndex;
      if (isTeam1) {
        newIndex = team1Index;
        do {
          newIndex = (newIndex + (isNext ? 1 : -1));
          if (newIndex < 0) newIndex = teams.length - 1;
          newIndex = newIndex % teams.length;
        } while (newIndex == team2Index && teams.length > 1);
        team1Index = newIndex;
        _fetchPlayersForSelectedTeam(teams[team1Index].id!, isTeam1: true);
      } else {
        newIndex = team2Index;
        do {
          newIndex = (newIndex + (isNext ? 1 : -1));
          if (newIndex < 0) newIndex = teams.length - 1;
          newIndex = newIndex % teams.length;
        } while (newIndex == team1Index && teams.length > 1);
        team2Index = newIndex;
        _fetchPlayersForSelectedTeam(teams[team2Index].id!, isTeam1: false);
      }
    });
  }

  // --- UI Build Methods ---

  /// Builds the team selection widget for one side (Team 1 or Team 2).
  Widget _buildTeamSelection(bool isTeam1) {
    int teamIndex = isTeam1 ? team1Index : team2Index;
    List<PlayerDTO> selectedPlayers = isTeam1
        ? selectedPlayersTeam1
        : selectedPlayersTeam2;

    if (teams.isEmpty || teamIndex >= teams.length || teamIndex < 0) {
      return const SizedBox.shrink();
    }

    final TeamDTO currentTeam = teams[teamIndex];

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded),
              tooltip: context.l('Previous team', 'Time anterior'),
              onPressed: () => _changeTeam(false, isTeam1),
            ),
            Flexible(
              child: Column(
                children: [
                  Text(
                    currentTeam.teamName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _buildTeamLogo(currentTeam.logoPath),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded),
              tooltip: context.l('Next team', 'Próximo time'),
              onPressed: () => _changeTeam(true, isTeam1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          context.l('Starters', 'Titulares'),
          style: TextStyle(
            color: ScoutColors.muted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        _buildPlayersGrid(selectedPlayers, isTeam1),
      ],
    );
  }

  /// Builds the grid of selected players for a team.
  Widget _buildPlayersGrid(List<PlayerDTO> selectedPlayers, bool isTeam1) {
    int playerCount = _getRequiredPlayersCount();
    List<PlayerDTO> availablePlayers = isTeam1 ? playersTeam1 : playersTeam2;

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (var index = 0; index < playerCount; index++)
          InkWell(
            borderRadius: BorderRadius.circular(9),
            onTap: availablePlayers.isEmpty
                ? null
                : () => _showPlayerSelectionDialog(
                    index,
                    isTeam1,
                    availablePlayers,
                  ),
            child: JerseyBadge(
              index < selectedPlayers.length
                  ? selectedPlayers[index].jerseyNumber
                  : '–',
            ),
          ),
      ],
    );
  }

  // Helper Widget for Team Logos (copied from HistoryScreen, ensure it's in a shared utility or duplicated)
  Widget _buildTeamLogo(String? logoPath) {
    // FIX: Use the larger size here for consistency
    final double logoSize =
        88.0; // Consistent with default in TeamsScreen's _buildTeamLogo
    if (logoPath != null && logoPath.isNotEmpty) {
      if (logoPath.startsWith('/data/') || logoPath.startsWith('file://')) {
        return Image.file(
          File(logoPath),
          width: logoSize,
          height: logoSize,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => Image.asset(
            "assets/images/TeamShieldIcon-cutout.png",
            width: logoSize,
            height: logoSize,
          ),
        );
      } else {
        return Image.network(
          logoPath,
          width: logoSize,
          height: logoSize,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => Image.asset(
            "assets/images/TeamShieldIcon-cutout.png",
            width: logoSize,
            height: logoSize,
          ),
        );
      }
    }
    return Image.asset(
      "assets/images/TeamShieldIcon-cutout.png",
      width: logoSize,
      height: logoSize,
    );
  }

  @override
  Widget build(BuildContext context) => ScoutScaffold(
    tab: ScoutTab.modes,
    appBar: AppBar(
      title: Text(
        context.l(
          'Set up ${widget.gameMode.replaceAll('x', ' × ')}',
          'Configurar ${widget.gameMode.replaceAll('x', ' × ')}',
        ),
      ),
    ),
    body: teams.length < 2
        ? const Center(child: CircularProgressIndicator())
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                children: [
                  for (final first in [true, false])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: _buildTeamSelection(first),
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed:
                        selectedPlayersTeam1.length ==
                                _getRequiredPlayersCount() &&
                            selectedPlayersTeam2.length ==
                                _getRequiredPlayersCount() &&
                            !_starting
                        ? _startGame
                        : null,
                    child: Text(context.l('Start match', 'Iniciar partida')),
                  ),
                ],
              ),
            ),
          ),
  );
}
