import 'package:sqflite/sqflite.dart';

import '../data/local_store.dart';
import '../dto/player_dto.dart';

class PlayerOperationResult {
  final bool success;
  final String? errorMessage;
  final String? userMessage;
  final PlayerDTO? player;
  PlayerOperationResult({
    required this.success,
    this.errorMessage,
    this.userMessage,
    this.player,
  });
}

class PlayerController {
  static PlayerDTO fromRow(Map<String, Object?> row) => PlayerDTO(
    idPlayer: row['id'] as int,
    playerName: row['name'] as String,
    jerseyNumber: row['jersey'] as String,
    teamId: row['team_id'] as int,
    teamName: row['team_name'] as String?,
  );

  Future<List<PlayerDTO>> fetchPlayersByTeamId(int teamId) async {
    final db = await LocalStore.instance.database;
    return (await db.rawQuery(
      'SELECT p.*, t.name AS team_name FROM players p JOIN teams t ON t.id = p.team_id WHERE p.team_id = ? ORDER BY p.id',
      [teamId],
    )).map(fromRow).toList();
  }

  Future<List<PlayerDTO>> fetchPlayersForSubstitution(int teamId) =>
      fetchPlayersByTeamId(teamId);

  Future<PlayerOperationResult> addPlayer({
    required String playerName,
    required String jerseyNumber,
    required int teamId,
  }) => _save(playerName, jerseyNumber, teamId: teamId);

  Future<PlayerOperationResult> editPlayer({
    required int playerId,
    required String playerName,
    required String jerseyNumber,
  }) => _save(playerName, jerseyNumber, playerId: playerId);

  Future<PlayerOperationResult> _save(
    String name,
    String jersey, {
    int? teamId,
    int? playerId,
  }) async {
    if (name.trim().isEmpty || jersey.trim().isEmpty) {
      return PlayerOperationResult(
        success: false,
        userMessage: 'Enter a name and jersey number.',
      );
    }
    try {
      final db = await LocalStore.instance.database;
      return await db.transaction((tx) async {
        final values = {'name': name.trim(), 'jersey': jersey.trim()};
        final int id;
        if (playerId == null) {
          id = await tx.insert('players', {...values, 'team_id': teamId});
        } else {
          final count = await tx.update(
            'players',
            values,
            where: 'id = ?',
            whereArgs: [playerId],
          );
          if (count == 0)
            return PlayerOperationResult(
              success: false,
              userMessage: 'Player not found.',
            );
          id = playerId;
        }
        final rows = await tx.query(
          'players',
          where: 'id = ?',
          whereArgs: [id],
        );
        return PlayerOperationResult(
          success: true,
          player: fromRow(rows.single),
        );
      });
    } on DatabaseException {
      return PlayerOperationResult(
        success: false,
        userMessage: 'Check whether that jersey number is already in use.',
      );
    }
  }

  Future<PlayerOperationResult> deletePlayer(int playerId) async {
    final db = await LocalStore.instance.database;
    return PlayerOperationResult(
      success:
          await db.delete('players', where: 'id = ?', whereArgs: [playerId]) >
          0,
    );
  }
}
