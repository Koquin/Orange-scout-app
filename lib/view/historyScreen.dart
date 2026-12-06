import 'app_language.dart';
import 'scout_theme.dart';
import 'scout_scaffold.dart';
import '../data/telemetry.dart';
import 'dart:io'; // Still needed for File.existsSync() but check its validity for web/other platforms
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Import your DTOs
import 'package:orange_scout/dto/match_dto.dart';
import 'package:orange_scout/dto/location_dto.dart'; // Ensure LocationDTO is imported for parsing
import 'package:orange_scout/dto/team_dto.dart'; // Ensure TeamDTO is imported for parsing

// Import your controllers
import 'package:orange_scout/controller/match_controller.dart';
import 'package:orange_scout/controller/location_controller.dart';
import 'package:orange_scout/util/persistent_snackbar.dart'; // Import your refactored Snackbar
import 'package:orange_scout/view/statScreen.dart'; // Your StatsScreen to navigate to

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  // Use MatchDTO for type safety
  List<MatchDTO> matches = [];
  bool isLoading = true;
  bool hasError = false; // Indicates a critical error fetching data

  final MatchController _matchController = MatchController();
  final LocationController _locationController = LocationController();

  @override
  void initState() {
    super.initState();
    _setPortraitOrientation(); // Set orientation early
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Telemetry.instance.logScreenView(
        screenName: 'HistoryScreen',
        screenClass: 'HistoryScreenState',
      );
    });
    _fetchMatches();
  }

  // Ensures portrait orientation
  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  Future<void> _fetchMatches() async {
    setState(() {
      isLoading = true;
      hasError = false; // Reset error state on new fetch attempt
    });
    Telemetry.instance.logEvent(name: 'fetch_matches_history_attempt');
    Telemetry.instance.log('Attempting to fetch user match history.');

    try {
      // Use controller to fetch matches, which now returns List<MatchDTO>
      List<MatchDTO> fetchedMatches = await _matchController.fetchUserMatches();

      setState(() {
        matches = fetchedMatches;
        isLoading = false;
        // Set hasError based on whether matches were fetched
        hasError = fetchedMatches.isEmpty;
      });

      if (fetchedMatches.isEmpty && mounted) {
        Telemetry.instance.logEvent(name: 'no_matches_found_history_screen');
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'No matches in your history yet.',
            'Ainda não há partidas no histórico.',
          ),
          backgroundColor: Theme.of(
            context,
          ).colorScheme.primary, // Using theme color
          textColor: Theme.of(context).colorScheme.onPrimary,
          icon: Icons.info_outline,
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e, s) {
      Telemetry.instance.recordError(
        e,
        s,
        reason: 'Error fetching user match history',
        fatal: false,
      );
      setState(() {
        isLoading = false;
        hasError = true; // Set error state if an exception occurs
      });
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Could not load match history. Try again.',
            'Não foi possível carregar o histórico. Tente novamente.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
          duration: const Duration(seconds: 5),
        );
      }
    }
  }

  /// Opens a specific match location on Google Maps.
  /// It receives a LocationDTO, which includes latitude and longitude.
  Future<void> _openMatchLocationOnMaps(LocationDTO location) async {
    Telemetry.instance.logEvent(
      name: 'open_single_match_location_button_tapped',
      parameters: {'location_id': location.id},
    );
    bool success = await _locationController.openMatchLocationOnMaps(
      location.id!,
    );

    if (!success && mounted) {
      PersistentSnackbar.show(
        context: context,
        message: context.l(
          'Could not open match location.',
          'Não foi possível abrir a localização da partida.',
        ),
        backgroundColor: Colors.red.shade700,
        textColor: Colors.white,
        icon: Icons.error_outline,
      );
    }
  }

  Future<void> _deleteMatch(int matchId) async {
    Telemetry.instance.logEvent(
      name: 'delete_match_button_tapped',
      parameters: {'match_id': matchId},
    );
    Telemetry.instance.log('Attempting to delete match: $matchId');

    // Show a confirmation dialog
    bool? confirmDelete = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(context.l('Delete match?', 'Excluir partida?')),
          content: Text(
            context.l(
              'This match will be removed from the local history.',
              'A partida será removida do histórico local.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(context.l('Cancel', 'Cancelar')),
              onPressed: () {
                Navigator.of(context).pop(false);
              },
            ),
            TextButton(
              child: Text(
                context.l('Delete', 'Excluir'),
                style: TextStyle(color: Colors.red),
              ),
              onPressed: () {
                Navigator.of(context).pop(true);
              },
            ),
          ],
        );
      },
    );

    if (confirmDelete == true) {
      bool success = await _matchController.deleteMatch(matchId);
      if (success && mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l('Match deleted.', 'Partida excluída.'),
          backgroundColor: Colors.green.shade700,
          textColor: Colors.white,
          icon: Icons.check_circle_outline,
        );
        _fetchMatches(); // Refresh the list after deletion
      } else if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Could not delete the match. Try again.',
            'Não foi possível excluir a partida. Tente novamente.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScoutScaffold(
      tab: widget.embedded ? null : ScoutTab.history,
      appBar: widget.embedded
          ? null
          : AppBar(title: Text(context.l('History', 'Histórico'))),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        color: ScoutColors.background,
        child: Column(
          children: [
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    )
                  : hasError
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            context.l(
                              'Could not load match history.',
                              'Não foi possível carregar o histórico de partidas.',
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: _fetchMatches,
                            child: Text(
                              context.l('Try again', 'Tentar novamente'),
                            ),
                          ),
                        ],
                      ),
                    )
                  : matches.isEmpty
                  ? Center(
                      child: Text(
                        'Start a match to see your history here!',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(color: Colors.white70),
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.builder(
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final match = matches[index];
                        final DateTime matchDate = DateTime.parse(
                          match.matchDate,
                        );
                        final String formattedDate =
                            "${matchDate.day.toString().padLeft(2, '0')}/${matchDate.month.toString().padLeft(2, '0')}/${matchDate.year}";

                        return Card(
                          margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                IconButton.filledTonal(
                                  icon: const Icon(
                                    Icons.bar_chart_rounded,
                                    color: ScoutColors.accent,
                                  ),
                                  tooltip: context.l(
                                    'View statistics',
                                    'Ver estatísticas',
                                  ),
                                  onPressed: match.idMatch == null
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute<void>(
                                              builder: (_) => StatsScreen(
                                                matchId: match.idMatch!,
                                              ),
                                            ),
                                          );
                                        },
                                ),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _matchTeam(
                                          match.teamOne.logoPath,
                                          match.teamOne.abbreviation,
                                        ),
                                      ),
                                      Flexible(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            FittedBox(
                                              child: Text(
                                                formattedDate,
                                                style: const TextStyle(
                                                  color: ScoutColors.muted,
                                                  fontSize: 10,
                                                ),
                                              ),
                                            ),
                                            FittedBox(
                                              child: Text(
                                                '${match.teamOneScore} × ${match.teamTwoScore}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 18,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: _matchTeam(
                                          match.teamTwo.logoPath,
                                          match.teamTwo.abbreviation,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: context.l(
                                    'Match options',
                                    'Opções da partida',
                                  ),
                                  onSelected: (action) {
                                    if (action == 'location') {
                                      _openMatchLocationOnMaps(match.location!);
                                    } else if (match.idMatch != null) {
                                      _deleteMatch(match.idMatch!);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    if (match.location?.id != null)
                                      PopupMenuItem(
                                        value: 'location',
                                        child: Text(
                                          context.l(
                                            'View location',
                                            'Ver localização',
                                          ),
                                        ),
                                      ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(
                                        context.l(
                                          'Delete match',
                                          'Excluir partida',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _matchTeam(String? logo, String abbreviation) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _buildTeamLogo(logo),
      const SizedBox(height: 5),
      Text(
        abbreviation,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
      ),
    ],
  );

  // Helper Widget for Team Logos
  Widget _buildTeamLogo(String? logoPath) {
    if (logoPath != null && logoPath.isNotEmpty) {
      // Check if it's a local file path
      if (logoPath.startsWith('/data/') || logoPath.startsWith('file://')) {
        return Image.file(
          File(logoPath),
          width: 30,
          height: 30,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => Image.asset(
            "assets/images/TeamShieldIcon-cutout.png",
            width: 30,
            height: 30,
          ),
        );
      } else {
        // Assume it's a network URL if not a local file path
        return Image.network(
          logoPath,
          width: 30,
          height: 30,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) => Image.asset(
            "assets/images/TeamShieldIcon-cutout.png",
            width: 30,
            height: 30,
          ),
        );
      }
    }
    return Image.asset(
      "assets/images/TeamShieldIcon-cutout.png",
      width: 30,
      height: 30,
    );
  }
}
