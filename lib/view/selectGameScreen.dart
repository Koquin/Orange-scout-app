import 'scout_theme.dart';
import '../data/telemetry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Import your controllers
import 'package:orange_scout/controller/match_controller.dart'; // Import MatchController for teams check

// Import your DTOs

// Import your utility
import 'package:orange_scout/util/persistent_snackbar.dart';

// Import your views
import 'package:orange_scout/view/selectTeamsNStarters.dart';
import 'package:orange_scout/view/teamsScreen.dart';

class SelectGameScreen extends StatefulWidget {
  const SelectGameScreen({super.key});

  @override
  _SelectGameScreenState createState() => _SelectGameScreenState();
}

class _SelectGameScreenState extends State<SelectGameScreen> {
  bool _opening = false;

  final MatchController _matchController = MatchController();

  @override
  void initState() {
    super.initState();
    _setPortraitOrientation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Telemetry.instance.logScreenView(
        screenName: 'SelectGameScreen',
        screenClass: 'SelectGameScreenState',
      );
    });
  }

  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  /// Handles the navigation logic based on game mode selection.
  /// Checks user validation and team count before proceeding.
  Future<void> _handleNavigation(String gameMode) async {
    if (_opening) return;
    setState(() => _opening = true);
    Telemetry.instance.logEvent(
      name: 'game_mode_selected',
      parameters: {'game_mode': gameMode},
    );

    // 2. Check if user has enough teams
    bool hasEnoughTeams = await _matchController.validateStartGame();

    Telemetry.instance.logEvent(
      name: 'user_teams_status',
      parameters: {'has_teams': hasEnoughTeams.toString()},
    );

    if (!mounted) return;
    setState(() => _opening = false);
    if (!hasEnoughTeams) {
      Telemetry.instance.logEvent(name: 'teams_needed_snackbar_shown');
      PersistentSnackbar.show(
        context: context,
        message: "Cadastre pelo menos dois times para iniciar uma partida.",
        actionLabel: "Cadastrar times",
        onActionPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const TeamsScreen()),
          );
        },
        backgroundColor: Colors.orange.shade700,
        textColor: Colors.white,
        icon: Icons.group,
        duration: const Duration(seconds: 5),
      );
      return;
    }

    // If validated and has enough teams, navigate to SelectTeamsNStarters
    Telemetry.instance.logEvent(
      name: 'navigate_to_select_teams_starters',
      parameters: {'game_mode': gameMode},
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SelectTeamsNStarters(gameMode: gameMode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          for (final size in [5, 3, 1])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('mode-$size'),
                  onTap: _opening
                      ? null
                      : () => _handleNavigation('${size}x$size'),
                  child: SizedBox(
                    height: 88,
                    child: Center(
                      child: Text(
                        '$size × $size',
                        style: const TextStyle(
                          color: ScoutColors.text,
                          fontWeight: FontWeight.w900,
                          fontSize: 44,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
