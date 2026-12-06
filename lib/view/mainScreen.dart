import 'data_settings.dart';
import '../data/telemetry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Import your DTOs
import 'package:orange_scout/dto/match_dto.dart';

// Import your controllers
import 'package:orange_scout/controller/match_controller.dart';
import 'package:orange_scout/util/persistent_snackbar.dart';

// Import your views
import 'package:orange_scout/view/gameScreen.dart';
import 'package:orange_scout/view/historyScreen.dart';
import 'package:orange_scout/view/selectGameScreen.dart';
import 'package:orange_scout/view/teamsScreen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  _MainScreenState createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _selectedIndex = widget.initialTab;

  final MatchController _matchController = MatchController();

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Telemetry.instance.logScreenView(
        screenName: 'MainScreen',
        screenClass: 'MainScreenState',
      );
      _checkLastUnfinishedMatch();
    });
  }

  /// Checks if there's a last unfinished match and prompts the user to continue it.
  Future<void> _checkLastUnfinishedMatch() async {
    debugPrint("Checking for last unfinished match...");
    final MatchDTO? lastMatch = await _matchController
        .checkLastUnfinishedMatch();

    if (mounted && lastMatch != null) {
      Telemetry.instance.logEvent(name: 'unfinished_match_dialog_shown');
      _showLastMatchDialog(lastMatch);
    } else {
      Telemetry.instance.logEvent(name: 'no_unfinished_match_to_show');
      debugPrint("No unfinished match found.");
    }
  }

  /// Displays a dialog asking the user to continue or discard an unfinished match.
  void _showLastMatchDialog(MatchDTO lastMatch) {
    debugPrint("Showing dialog for unfinished match: ${lastMatch.idMatch}");
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF3A2E2E),
        title: const Text(
          "Partida em andamento",
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          "Deseja retomar a partida salva ou descartá-la?",
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Telemetry.instance.logEvent(
                name: 'unfinished_match_dialog_discard',
              );
              Navigator.of(context).pop();

              final bool success = await _matchController.deleteMatch(
                lastMatch.idMatch!,
              );
              if (success && mounted) {
                PersistentSnackbar.show(
                  context: context,
                  message: "Partida descartada.",
                  backgroundColor: Colors.green.shade700,
                  textColor: Colors.white,
                  icon: Icons.check_circle_outline,
                );
              } else if (mounted) {
                PersistentSnackbar.show(
                  context: context,
                  message: "Não foi possível descartar a partida.",
                  backgroundColor: Colors.red.shade700,
                  textColor: Colors.white,
                  icon: Icons.error_outline,
                );
              }
            },
            child: const Text(
              "Descartar",
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
          TextButton(
            onPressed: () {
              Telemetry.instance.logEvent(
                name: 'unfinished_match_dialog_continue',
              );
              Navigator.of(context).pop();

              // Navigate to GameScreen with loaded data
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => GameScreen(
                    teamOneScore: lastMatch.teamOneScore,
                    teamTwoScore: lastMatch.teamTwoScore,
                    userId: 0, // Assumindo que userId nunca será nulo aqui
                    matchId: lastMatch.idMatch,
                    team1: lastMatch.teamOne,
                    team2: lastMatch.teamTwo,
                    startersTeam1: lastMatch.startersTeam1,
                    startersTeam2: lastMatch.startersTeam2,
                    gameMode: lastMatch.gameMode,
                    initialPlayerStats: lastMatch.stats,
                  ),
                ),
              );
            },
            child: const Text(
              "Retomar",
              style: TextStyle(color: Colors.greenAccent),
            ),
          ),
        ],
      ),
    );
  }

  /// Handles tap events on the bottom navigation bar.
  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Telemetry.instance.logEvent(
      name: 'bottom_nav_item_tapped',
      parameters: {'index': index},
    );
  }

  /// Returns the widget corresponding to the selected navigation tab.
  Widget _getSelectedPage() {
    switch (_selectedIndex) {
      case 0:
        return const SelectGameScreen();
      case 1:
        return const TeamsScreen();
      case 2:
        return const HistoryScreen();
      default:
        return Container();
    }
  }

  @override
  Widget build(BuildContext context) {
    _setPortraitOrientation();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: const Text(
          "Orange Scout",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF3A2E2E),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            tooltip: 'Dados e privacidade',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DataSettings()),
            ),
          ),
        ],
      ),
      body: _getSelectedPage(),
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFF3A2E2E),
        selectedItemColor: Colors.orange,
        unselectedItemColor: Colors.white,
        type: BottomNavigationBarType.fixed,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: [
          BottomNavigationBarItem(
            icon: Image.asset(
              _selectedIndex == 0
                  ? 'assets/images/StartGameButtonIconSelected.png'
                  : 'assets/images/StartGameButtonIcon.png',
              width: 80,
              height: 80,
            ),
            label: 'Start game',
          ),
          BottomNavigationBarItem(
            icon: Image.asset(
              _selectedIndex == 1
                  ? 'assets/images/TeamsSelectedButtonIcon.png'
                  : 'assets/images/TeamsButtonIcon.png',
              width: 80,
              height: 80,
            ),
            label: 'Teams',
          ),
          BottomNavigationBarItem(
            icon: Image.asset(
              _selectedIndex == 2
                  ? 'assets/images/HistoryButtonIconSelected.png'
                  : 'assets/images/HistoryButtonIcon.png',
              width: 80,
              height: 80,
            ),
            label: 'History',
          ),
        ],
      ),
    );
  }

  // Helper for orientation
  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }
}
