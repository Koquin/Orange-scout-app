import 'app_language.dart';
import 'scout_theme.dart';
import 'scout_scaffold.dart';
import '../data/telemetry.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:orange_scout/view/createTeamScreen.dart';
// Import your DTOs
import 'package:orange_scout/dto/team_dto.dart';
import 'package:orange_scout/dto/player_dto.dart'; // Import PlayerDTO

// Import your controllers
import 'package:orange_scout/controller/player_controller.dart';
import 'package:orange_scout/controller/team_controller.dart';

// Import your utility
import 'package:orange_scout/util/persistent_snackbar.dart';

class EditTeamScreen extends StatefulWidget {
  final int teamId;

  const EditTeamScreen({super.key, required this.teamId});

  @override
  State<EditTeamScreen> createState() => _EditTeamScreenState();
}

class _EditTeamScreenState extends State<EditTeamScreen> {
  // CORREÇÃO: Mude a lista para PlayerDTO
  List<PlayerDTO> players = [];
  bool isLoading = true;
  bool _hasError = false; // Novo: Para erros críticos de carregamento

  final PlayerController _playerController = PlayerController();
  final TeamController _teamController = TeamController();

  // Variáveis para edição de detalhes do time (se forem editadas nesta tela)
  final TextEditingController _teamNameController = TextEditingController();
  final TextEditingController _abbreviationController = TextEditingController();
  String? _logoPath; // Caminho da logo
  File? _selectedImage; // Imagem selecionada para upload
  bool _isFetchingDetails =
      false; // Para controlar o carregamento dos detalhes do time

  final String fallbackImage =
      "assets/images/TeamShieldIcon-cutout.png"; // Garanta que esta variável seja acessível globalmente ou no estado

  @override
  void initState() {
    super.initState();
    _setPortraitOrientation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Telemetry.instance.logScreenView(
        screenName: 'EditTeamPlayersScreen',
        screenClass: 'EditTeamScreenState',
        parameters: {'team_id': widget.teamId},
      );
    });
    // Chamadas para carregar detalhes do time e jogadores
    _fetchTeamDetails(); // Para preencher nome/logo/abrev. (se editável nesta tela)
    _fetchPlayers();
  }

  @override
  void dispose() {
    _teamNameController.dispose();
    _abbreviationController.dispose();
    super.dispose();
  }

  // Garante orientação de retrato para esta tela
  void _setPortraitOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  /// Busca os detalhes do time existente para preencher o formulário (se necessário para edição de detalhes).
  /// Esta lógica foi consolidada no CreateTeamScreen para evitar duplicação,
  /// mas se EditTeamScreen também tiver campos de nome/logo, a lógica é assim.
  Future<void> _fetchTeamDetails() async {
    setState(() {
      _isFetchingDetails = true;
      isLoading = true; // Para desabilitar tudo enquanto carrega
    });
    Telemetry.instance.logEvent(
      name: 'fetch_team_details_attempt_edit_screen',
      parameters: {'team_id': widget.teamId},
    );
    Telemetry.instance.log(
      'Trying to fetch team details to edit: ${widget.teamId}',
    );

    final TeamDTO? fetchedTeamData = await _teamController.fetchTeamDetails(
      widget.teamId,
    );

    if (mounted) {
      if (fetchedTeamData != null) {
        // Preencher controladores com os dados do time
        _teamNameController.text = fetchedTeamData.teamName;
        _abbreviationController.text = fetchedTeamData.abbreviation;
        _logoPath = fetchedTeamData.logoPath;
        if (_logoPath != null &&
            (_logoPath!.startsWith('/data/') ||
                _logoPath!.startsWith('file://') ||
                File(_logoPath!).existsSync())) {
          _selectedImage = File(_logoPath!);
        } else {
          _selectedImage = null;
        }
        Telemetry.instance.logEvent(
          name: 'team_details_fetched_success_edit_screen',
          parameters: {'team_id': widget.teamId},
        );
      } else {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Could not load the team details.',
            'Não foi possível carregar os dados do time.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
        Telemetry.instance.logEvent(
          name: 'fetch_team_details_failed_edit_screen',
          parameters: {'team_id': widget.teamId, 'reason': 'not_found'},
        );
        Navigator.pop(context); // Volta se não conseguir carregar os detalhes
      }
    }
    setState(() {
      _isFetchingDetails = false;
      isLoading = false; // Reabilita a UI
    });
  }

  Future<void> _fetchPlayers() async {
    setState(() {
      isLoading = true;
      _hasError = false; // Reseta o estado de erro
    });
    Telemetry.instance.logEvent(
      name: 'fetch_players_for_team_attempt',
      parameters: {'team_id': widget.teamId},
    );
    Telemetry.instance.log(
      'Trying to fetch player for the team: ${widget.teamId}.',
    );

    try {
      // CORREÇÃO: O controlador já retorna List<PlayerDTO>
      List<PlayerDTO> fetchedPlayers = await _playerController
          .fetchPlayersByTeamId(widget.teamId);

      setState(() {
        players = fetchedPlayers; // Atribui diretamente a lista de PlayerDTOs
        isLoading = false;
      });

      if (fetchedPlayers.isEmpty && mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'No players on this team yet.',
            'Este time ainda não tem jogadores.',
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          textColor: Theme.of(context).colorScheme.onPrimary,
          icon: Icons.info_outline,
        );
        Telemetry.instance.logEvent(name: 'no_players_found_for_team');
      }
    } catch (e, s) {
      Telemetry.instance.recordError(
        e,
        s,
        reason: 'Error fetching players for the team: ${widget.teamId}',
      );
      setState(() {
        isLoading = false;
        _hasError = true;
      });
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Could not load players. Try again.',
            'Não foi possível carregar os jogadores. Tente novamente.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
      }
    }
  }

  /// Adiciona uma nova linha para um jogador (estado local antes de salvar no backend).
  void addNewPlayerRow() {
    setState(() {
      // CORREÇÃO: Adiciona um PlayerDTO "vazio" para o novo jogador
      players.add(
        PlayerDTO(
          idPlayer: null, // ID nulo para novo jogador
          playerName: '',
          jerseyNumber: '',
          // teamId e teamName serão preenchidos na hora de enviar ao backend
        ),
      );
    });
    Telemetry.instance.logEvent(name: 'add_new_player_row');
  }

  /// Confirma e salva um novo jogador no backend.
  Future<void> confirmNewPlayer(int index, String name, String number) async {
    if (name.isEmpty || number.isEmpty) {
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l(
            'Enter the player\'s name and number.',
            'Informe o nome e o número do jogador.',
          ),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
        );
      }
      Telemetry.instance.logEvent(
        name: 'add_player_failed',
        parameters: {'reason': 'empty_fields_dialog'},
      );
      return;
    }

    setState(() => isLoading = true);
    // CORREÇÃO: Chama o controlador com os dados corretos
    final PlayerOperationResult result = await _playerController.addPlayer(
      playerName: name,
      jerseyNumber: number,
      teamId: widget.teamId, // Passa o ID do time
    );

    if (mounted) {
      if (result.success) {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l('Player added.', 'Jogador cadastrado.')
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.green.shade700,
          textColor: Colors.white,
          icon: Icons.check_circle_outline,
        );
        await _fetchPlayers(); // Atualiza a lista após adicionar
      } else {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l(
                  'Could not add the player.',
                  'Não foi possível cadastrar o jogador.',
                )
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
      }
    }
    setState(() => isLoading = false);
  }

  /// Deleta um jogador do backend.
  Future<void> deletePlayer(int index) async {
    final PlayerDTO playerToDelete =
        players[index]; // CORREÇÃO: Pega o PlayerDTO
    final id = playerToDelete.idPlayer; // CORREÇÃO: Acessa idPlayer

    if (id == null) {
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l('Player not found.', 'Jogador não encontrado.'),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
        );
      }
      Telemetry.instance.logEvent(
        name: 'delete_player_failed',
        parameters: {'reason': 'player_id_null'},
      );
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l('Delete player?', 'Excluir jogador?')),
        content: Text(
          context.l(
            'Do you want to delete this player?',
            'Deseja excluir este jogador?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Telemetry.instance.logEvent(name: 'delete_player_canceled');
              Navigator.of(context).pop(false);
            },
            child: Text(context.l('Cancel', 'Cancelar')),
          ),
          TextButton(
            onPressed: () {
              Telemetry.instance.logEvent(name: 'delete_player_confirmed');
              Navigator.of(context).pop(true);
            },
            child: Text(
              context.l('Delete', 'Excluir'),
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirm == null || !confirm) return;

    setState(() => isLoading = true);
    // CORREÇÃO: Chama o controlador e trata o resultado
    final PlayerOperationResult result = await _playerController.deletePlayer(
      id,
    );

    if (mounted) {
      if (result.success) {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l('Player deleted.', 'Jogador excluído.')
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.green.shade700,
          textColor: Colors.white,
          icon: Icons.check_circle_outline,
        );
        await _fetchPlayers(); // Atualiza a lista após deletar
      } else {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l(
                  'Could not delete the player.',
                  'Não foi possível excluir o jogador.',
                )
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
      }
    }
    setState(() => isLoading = false);
  }

  /// Edita um jogador existente no backend.
  Future<void> editPlayer(int index) async {
    final PlayerDTO playerToEdit = players[index]; // CORREÇÃO: Pega o PlayerDTO
    final id = playerToEdit.idPlayer; // CORREÇÃO: Acessa idPlayer

    if (id == null) {
      if (mounted) {
        PersistentSnackbar.show(
          context: context,
          message: context.l('Player not found.', 'Jogador não encontrado.'),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
        );
      }
      Telemetry.instance.logEvent(
        name: 'edit_player_failed',
        parameters: {'reason': 'player_id_null'},
      );
      return;
    }

    setState(() => isLoading = true);
    // CORREÇÃO: Chama o controlador e trata o resultado
    final PlayerOperationResult result = await _playerController.editPlayer(
      playerId: id,
      playerName: playerToEdit.playerName, // CORREÇÃO: Acessa playerName
      jerseyNumber: playerToEdit.jerseyNumber, // CORREÇÃO: Acessa jerseyNumber
    );

    if (mounted) {
      if (result.success) {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l('Player updated.', 'Jogador atualizado com sucesso!')
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.green.shade700,
          textColor: Colors.white,
          icon: Icons.check_circle_outline,
        );
        await _fetchPlayers(); // Atualiza a lista após editar
      } else {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l(
                  'Could not update the player.',
                  'Não foi possível atualizar o jogador.',
                )
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
      }
    }
    setState(() => isLoading = false);
  }

  /// Exibe um diálogo para editar nome e número de um jogador existente.
  void showEditDialog(int index) {
    Telemetry.instance.logEvent(
      name: 'edit_player_dialog_opened',
      parameters: {'player_id': players[index].idPlayer},
    ); // CORREÇÃO: idPlayer
    final PlayerDTO player = players[index]; // CORREÇÃO: PlayerDTO
    final TextEditingController nameController = TextEditingController(
      text: player.playerName,
    ); // CORREÇÃO: playerName
    final TextEditingController numberController = TextEditingController(
      text: player.jerseyNumber,
    ); // CORREÇÃO: jerseyNumber

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.grey[900],
          title: Text(
            context.l('Edit player', 'Editar jogador'),
            style: TextStyle(color: Colors.white),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: numberController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.l('Jersey number', 'Número da camisa'),
                  labelStyle: TextStyle(color: Colors.white70),
                ), // Localizado
                style: const TextStyle(color: Colors.white),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ], // Apenas dígitos
              ),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: context.l('Player name', 'Nome do jogador'),
                  labelStyle: TextStyle(color: Colors.white70),
                ), // Localizado
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
          actions: [
            TextButton(
              child: Text(
                context.l('Cancel', 'Cancelar'),
                style: TextStyle(color: Colors.red),
              ),
              onPressed: () {
                Telemetry.instance.logEvent(
                  name: 'edit_player_dialog_canceled',
                );
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: Text(
                context.l('Save', 'Salvar'),
                style: TextStyle(color: Colors.green),
              ),
              onPressed: () {
                Telemetry.instance.logEvent(name: 'edit_player_dialog_saved');
                // CORREÇÃO: Atualiza o PlayerDTO no estado local antes de chamar o backend
                setState(() {
                  players[index] = players[index].copyWith(
                    // Usa copyWith para atualizar PlayerDTO
                    playerName: nameController.text,
                    jerseyNumber: numberController.text,
                  );
                });
                Navigator.of(context).pop();
                editPlayer(index); // Chama o método para enviar ao backend
              },
            ),
          ],
        );
      },
    );
  }

  /// Deleta um time completo do backend.
  Future<void> _deleteTeam() async {
    Telemetry.instance.logEvent(name: 'delete_team_button_tapped_edit_screen');
    final bool? confirmDelete = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(context.l('Delete team?', 'Excluir time?')),
          content: Text(
            context.l(
              'Delete this team and all its players? This cannot be undone.',
              'Excluir este time e todos os jogadores? A ação é permanente.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Telemetry.instance.logEvent(name: 'delete_team_canceled');
                Navigator.of(context).pop(false);
              },
              child: Text(context.l('Cancel', 'Cancelar')),
            ),
            TextButton(
              onPressed: () {
                Telemetry.instance.logEvent(name: 'delete_team_confirmed');
                Navigator.of(context).pop(true);
              },
              child: Text(
                context.l('Delete', 'Excluir'),
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (confirmDelete == null || !confirmDelete) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    // CORREÇÃO: Chama o controlador e trata o resultado
    final TeamOperationResult result = await _teamController.deleteTeam(
      widget.teamId,
    );

    if (mounted) {
      if (result.success) {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l('Team deleted.', 'Time excluído.')
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.green.shade700,
          textColor: Colors.white,
          icon: Icons.check_circle_outline,
        );
        Navigator.pop(
          context,
          true,
        ); // Retorna 'true' para a tela pai (TeamsScreen)
      } else {
        PersistentSnackbar.show(
          context: context,
          message: result.userMessage == null
              ? context.l(
                  'Could not delete the team.',
                  'Não foi possível excluir o time.',
                )
              : context.translateMessage(result.userMessage!),
          backgroundColor: Colors.red.shade700,
          textColor: Colors.white,
          icon: Icons.error_outline,
        );
      }
    }
    setState(() {
      isLoading = false;
    });
  }

  /// Constrói uma linha de jogador no ListView (existente ou novo).
  Widget _buildPlayerRow(PlayerDTO player, int index) {
    // CORREÇÃO: Parâmetro PlayerDTO
    // Se o jogador é novo (ainda não salvo), exibe os campos de entrada
    if (player.idPlayer == null) {
      // CORREÇÃO: idPlayer para verificar se é novo
      TextEditingController nameController = TextEditingController(
        text: player.playerName,
      );
      TextEditingController numberController = TextEditingController(
        text: player.jerseyNumber,
      );

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: ScoutColors.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListTile(
          title: Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  // Use TextField for inline editing
                  controller: numberController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: context.l('No.', 'Nº'),
                    hintStyle: TextStyle(color: Colors.white54),
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(color: Colors.white),
                  onChanged: (value) {
                    // Update the local DTO in state as user types
                    players[index] = players[index].copyWith(
                      jerseyNumber: value,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 4,
                child: TextField(
                  // Use TextField for inline editing
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: context.l('Name', 'Nome'), // Localizado
                    hintStyle: TextStyle(color: Colors.white54),
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(color: Colors.white),
                  onChanged: (value) {
                    // Update the local DTO in state as user types
                    players[index] = players[index].copyWith(playerName: value);
                  },
                ),
              ),
              // Botão de confirmar apenas para novos jogadores
              IconButton(
                icon: const Icon(Icons.check, color: Colors.green),
                onPressed: () {
                  Telemetry.instance.logEvent(
                    name: 'add_new_player_confirm_button_tapped',
                  );
                  // CORREÇÃO: Passa os valores dos controladores, não do player local
                  confirmNewPlayer(
                    index,
                    nameController.text,
                    numberController.text,
                  );
                },
              ),
            ],
          ),
        ),
      );
    }

    // Para jogadores já existentes e salvos
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      decoration: BoxDecoration(
        color: ScoutColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: JerseyBadge(player.jerseyNumber),
        title: Text(
          player.playerName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(context.l('Player', 'Jogador')),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            Telemetry.instance.logEvent(
              name: 'player_popup_menu_selected',
              parameters: {'action': value},
            );
            if (value == 'edit') {
              showEditDialog(index);
            } else if (value == 'delete') {
              deletePlayer(index);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'edit',
              child: Text(context.l('Edit player', 'Editar jogador')),
            ), // Localizado
            PopupMenuItem(
              value: 'delete',
              child: Text(context.l('Delete player', 'Excluir jogador')),
            ), // Localizado
          ],
          icon: const Icon(Icons.more_vert, color: Colors.white),
        ),
      ),
    );
  }

  /// Constrói o botão "Novo jogador".
  Widget buildNewPlayerButton() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      decoration: BoxDecoration(
        color: ScoutColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        title: TextButton(
          onPressed: () {
            Telemetry.instance.logEvent(name: 'new_player_button_tapped');
            addNewPlayerRow();
          },
          child: Text(
            context.l('Add player', 'Adicionar jogador'),
            style: TextStyle(color: ScoutColors.accent),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _setPortraitOrientation();
    return ScoutScaffold(
      tab: ScoutTab.teams,
      appBar: AppBar(
        title: Text(
          context.l('Roster', 'Elenco'),
        ), // Título fixo para edição, ou pode ser TeamName
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Telemetry.instance.logEvent(
              name: 'edit_team_players_back_button_tapped',
              parameters: {'team_id': widget.teamId},
            );
            Navigator.pop(
              context,
              true,
            ); // Pop with true to indicate possible changes
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.white, size: 28),
            tooltip: context.l('Edit team', 'Editar time'), // Localizado
            onPressed: isLoading
                ? null
                : () async {
                    // Desabilita se estiver carregando
                    Telemetry.instance.logEvent(
                      name: 'edit_team_details_button_tapped',
                      parameters: {'team_id': widget.teamId},
                    );
                    // Navega para CreateTeamScreen para editar os detalhes do time (nome, abreviação, logo)
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            CreateTeamScreen(teamId: widget.teamId),
                      ),
                    );
                    // Se a tela de edição de detalhes retornar 'true', atualiza a lista de jogadores
                    if (result == true) {
                      _fetchTeamDetails(); // Refresh details (name, logo)
                      if (mounted) {
                        PersistentSnackbar.show(
                          context: context,
                          message: context.l(
                            'Team updated.',
                            'Time atualizado.',
                          ),
                          backgroundColor: Colors.blueGrey.shade700,
                          textColor: Colors.white,
                          icon: Icons.refresh,
                        );
                      }
                    }
                  },
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.white, size: 28),
            tooltip: context.l('Delete team', 'Excluir time'), // Localizado
            onPressed: isLoading
                ? null
                : _deleteTeam, // Desabilita se estiver carregando
          ),
        ],
      ),
      body: Container(
        color: ScoutColors.background,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        child:
            _isFetchingDetails ||
                isLoading // Mostra loading para busca de detalhes OU operações de jogador
            ? const Center(
                child: CircularProgressIndicator(color: Colors.white),
              )
            : _hasError // Exibe erro se houver um problema crítico de carregamento
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      context.l(
                        'Could not load players.',
                        'Não foi possível carregar os jogadores.',
                      ),
                      style: TextStyle(color: Colors.red, fontSize: 18),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: _fetchPlayers,
                      child: Text(context.l('Try again', 'Tentar novamente')),
                    ),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Novo: Exibe o nome do time sendo editado
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Text(
                      _teamNameController.text.isNotEmpty
                          ? _teamNameController.text
                          : context.l(
                              'Loading team name…',
                              'Carregando nome do time…',
                            ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount:
                          players.length + 1, // +1 para o botão "Novo jogador"
                      itemBuilder: (context, index) {
                        if (index < players.length) {
                          return _buildPlayerRow(
                            players[index],
                            index,
                          ); // Usa _buildPlayerRow
                        } else {
                          return buildNewPlayerButton(); // Usa buildNewPlayerButton
                        }
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
