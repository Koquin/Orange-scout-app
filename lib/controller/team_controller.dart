import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../data/local_store.dart';
import '../dto/team_dto.dart';

class TeamOperationResult {
  final bool success;
  final String? errorMessage;
  final String? userMessage;

  TeamOperationResult({
    required this.success,
    this.errorMessage,
    this.userMessage,
  });
}

class TeamController {
  static TeamDTO _team(Map<String, Object?> row) => TeamDTO(
    id: row['id'] as int,
    teamName: row['name'] as String,
    abbreviation: row['abbreviation'] as String,
    logoPath: row['logo'] as String?,
  );

  Future<List<TeamDTO>> fetchUserTeams() async {
    final db = await LocalStore.instance.database;
    return (await db.query(
      'teams',
      orderBy: 'name COLLATE NOCASE',
    )).map(_team).toList();
  }

  Future<TeamDTO?> fetchTeamDetails(int teamId) async {
    final db = await LocalStore.instance.database;
    final rows = await db.query('teams', where: 'id = ?', whereArgs: [teamId]);
    return rows.isEmpty ? null : _team(rows.single);
  }

  Future<TeamOperationResult> saveOrUpdateTeam(TeamDTO team) async {
    try {
      final name = team.teamName.trim();
      final abbreviation = team.abbreviation.trim();
      if (name.isEmpty || abbreviation.isEmpty) {
        return TeamOperationResult(
          success: false,
          userMessage: 'Enter a name and abbreviation.',
        );
      }
      var logo = team.logoPath;
      if (logo != null && path.isAbsolute(logo)) {
        final dir = await getApplicationDocumentsDirectory();
        if (!path.isWithin(dir.path, logo)) {
          final target = path.join(
            dir.path,
            'logo_${LocalStore.newSyncId()}${path.extension(logo)}',
          );
          logo = (await File(logo).copy(target)).path;
        }
      }
      final db = await LocalStore.instance.database;
      final values = {'name': name, 'abbreviation': abbreviation, 'logo': logo};
      final changed = team.id == null
          ? await db.insert('teams', values)
          : await db.update(
              'teams',
              values,
              where: 'id = ?',
              whereArgs: [team.id],
            );
      return TeamOperationResult(success: changed > 0);
    } catch (_) {
      return TeamOperationResult(
        success: false,
        userMessage: 'Could not save the team.',
      );
    }
  }

  Future<TeamOperationResult> deleteTeam(int teamId) async {
    final db = await LocalStore.instance.database;
    return TeamOperationResult(
      success:
          await db.delete('teams', where: 'id = ?', whereArgs: [teamId]) > 0,
    );
  }
}
