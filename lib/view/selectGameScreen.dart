import 'app_language.dart';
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
        message: context.l(
          'Create at least two teams to start a match.',
          'Cadastre pelo menos dois times para iniciar uma partida.',
        ),
        actionLabel: context.l('Create teams', 'Cadastrar times'),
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
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _modeCard(5, 'five'),
                  const SizedBox(height: 12),
                  _modeCard(3, 'three'),
                  const SizedBox(height: 12),
                  _modeCard(1, 'one'),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _modeCard(int size, String photo) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: SizedBox(
      height: 140,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/mode-$photo.webp',
            fit: BoxFit.cover,
            excludeFromSemantics: true,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x50201629), Color(0xB8201629)],
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey('mode-$size'),
              onTap: _opening ? null : () => _handleNavigation('${size}x$size'),
              child: Center(
                child: Text(
                  '$size × $size',
                  style: const TextStyle(
                    color: ScoutColors.text,
                    fontWeight: FontWeight.w900,
                    fontSize: 50,
                    letterSpacing: 2,
                    shadows: [Shadow(color: Colors.black87, blurRadius: 12)],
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
