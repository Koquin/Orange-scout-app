import 'app_language.dart';
import 'scout_scaffold.dart';
import '../data/telemetry.dart';
import 'dart:io'; // Still needed for File.existsSync() but check its validity for web/other platforms
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Import your DTOs
import 'package:orange_scout/dto/team_dto.dart';

// Import your controllers
import 'package:orange_scout/controller/team_controller.dart';

// Import your utility
import 'package:orange_scout/util/persistent_snackbar.dart';

// Import your views
import 'package:orange_scout/view/createTeamScreen.dart'; // Assuming this screen exists
import 'package:orange_scout/view/editTeamScreen.dart'; // Assuming this screen exists

class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  _TeamsScreenState createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  // Use TeamDTO for type safety
  List<TeamDTO> _teams = [];
  bool _isLoading = true;
  bool _hasError = false; // Added to indicate a critical error fetching data

  final String fallbackImage = "assets/images/TeamShieldIcon-cutout.png";

  final TeamController _teamController = TeamController();

  @override
  void initState() {
    super.initState();
    _setPortraitOrientation(); // Set orientation early
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Telemetry.instance.logScreenView(
        screenName: 'TeamsScreen',
        screenClass: 'TeamsScreenState',
      );
    });
    _fetchTeams();
  }

  // Ensures portrait orientation
  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  /// Fetches teams for the authenticated user from the backend.
  /// Handles loading, empty, and error states.
  Future<void> _fetchTeams() async {
    setState(() {
      _isLoading = true;
      _hasError = false; // Reset error state on new fetch attempt
    });
    Telemetry.instance.logEvent(name: 'fetch_teams_attempt_screen');
    Telemetry.instance.log('Attempting to fetch user teams for TeamsScreen.');

    try {
      // Use controller to fetch teams, which now returns List<TeamDTO>
      List<TeamDTO> fetchedTeams = await _teamController.fetchUserTeams();

      setState(() {
        _teams = fetchedTeams;
        _isLoading = false;
        _hasError = false; // No general error if list is just empty
      });

      if (fetchedTeams.isEmpty && mounted) {
        Telemetry.instance.logEvent(name: 'no_teams_found_screen');
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'No teams yet. Create one to get started.',
            'Nenhum time cadastrado. Crie um para começar.',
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
        reason: 'Error fetching user teams in TeamsScreen',
        fatal: false,
      );
      setState(() {
        _isLoading = false;
        _hasError = true; // Set error state if an exception occurs
      });
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Could not load teams. Try again.',
            'Não foi possível carregar os times. Tente novamente.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
          duration: const Duration(seconds: 5),
        );
      }
    }
  }

  /// Navigates to EditTeamScreen and refreshes team list upon return.
  void _editTeam(int teamId) async {
    Telemetry.instance.logEvent(
      name: 'edit_team_button_tapped',
      parameters: {'team_id': teamId},
    );

    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => EditTeamScreen(teamId: teamId)),
    );

    // Refresh teams if EditTeamScreen indicates a change (e.g., deleted, updated)
    if (result == true && mounted) {
      await _fetchTeams(); // Await fetchTeams to ensure state is updated before next check
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Team list updated.',
            'Lista de times atualizada.',
          ),
          backgroundColor: Colors.blueGrey.shade700,
          textColor: Colors.white,
          icon: Icons.refresh,
          duration: const Duration(seconds: 2),
        );
        Telemetry.instance.logEvent(
          name: 'team_list_refreshed_after_edit_delete',
        );
      }
    }
  }

  /// Navigates to CreateTeamScreen and refreshes team list upon return.
  void _createTeam() async {
    Telemetry.instance.logEvent(name: 'add_team_button_tapped');
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateTeamScreen(teamId: null),
      ), // teamId is null for creation
    );
    // Refresh teams if CreateTeamScreen indicates a change
    if (result == true && mounted) {
      await _fetchTeams(); // Await fetchTeams to ensure state is updated before next check
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l('Team created.', 'Time cadastrado.'),
          backgroundColor: Colors.green.shade700,
          textColor: Colors.white,
          icon: Icons.check_circle_outline,
          duration: const Duration(seconds: 3),
        );
      }
    }
  }

  // Helper Widget for Team Logos
  Widget _buildTeamLogo(String? logoPath, {double size = 100}) {
    // Added size parameter for flexibility
    // Consider adding a network image widget here if logoPath is a URL
    if (logoPath != null && logoPath.isNotEmpty) {
      // Check if it's a local file path
      if (logoPath.startsWith('/data/') ||
          logoPath.startsWith('file://') ||
          File(logoPath).existsSync()) {
        return Image.file(
          File(logoPath),
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) =>
              Image.asset(fallbackImage, width: size, height: size),
        );
      } else {
        // Assume it's a network URL if not a local file path or local file doesn't exist
        return Image.network(
          logoPath,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (c, e, s) =>
              Image.asset(fallbackImage, width: size, height: size),
        );
      }
    }
    return Image.asset(fallbackImage, width: size, height: size);
  }

  @override
  Widget build(BuildContext context) => ScoutScaffold(
    tab: widget.embedded ? null : ScoutTab.teams,
    appBar: widget.embedded ? null : AppBar(title: const Text('Orange Scout')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l('Teams', 'Times'),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton.filled(
                      tooltip: context.l('Add team', 'Adicionar time'),
                      onPressed: _createTeam,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ),
            ),
            if (_isLoading)
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_hasError)
              SliverFillRemaining(
                child: Center(
                  child: TextButton(
                    onPressed: _fetchTeams,
                    child: Text(
                      context.l(
                        'Try loading teams again',
                        'Tentar carregar os times novamente',
                      ),
                    ),
                  ),
                ),
              )
            else if (_teams.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Text(
                    context.l('No teams yet.', 'Nenhum time cadastrado.'),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                sliver: SliverGrid.builder(
                  itemCount: _teams.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.32,
                  ),
                  itemBuilder: (context, index) {
                    final team = _teams[index];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _editTeam(team.id!),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Expanded(
                                child: _buildTeamLogo(team.logoPath, size: 88),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                team.teamName,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
