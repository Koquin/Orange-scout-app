import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../data/team_report.dart';
import '../data/team_report_pdf.dart';
import 'app_language.dart';
import 'scout_scaffold.dart';
import 'scout_theme.dart';

class TeamReportScreen extends StatefulWidget {
  const TeamReportScreen({
    super.key,
    required this.team,
    required this.matchDetails,
    required this.payload,
  });

  final String team;
  final String matchDetails;
  final Map<String, Object> payload;

  @override
  State<TeamReportScreen> createState() => _TeamReportScreenState();
}

class _TeamReportScreenState extends State<TeamReportScreen> {
  late Future<TeamReport> _report = _generate();
  bool _exporting = false;

  Future<TeamReport> _generate() => TeamReportApi().generate(widget.payload);

  List<TeamReportSection> _sections(TeamReport report) => [
    (
      title: context.l('Overview', 'Resumo'),
      paragraphs: [report.summary],
      bulleted: false,
    ),
    (
      title: context.l('Strengths', 'Pontos fortes'),
      paragraphs: report.strengths,
      bulleted: true,
    ),
    (
      title: context.l('Areas to improve', 'Pontos a melhorar'),
      paragraphs: report.improvements,
      bulleted: true,
    ),
    (
      title: context.l('Player highlights', 'Destaques dos jogadores'),
      paragraphs: report.playerHighlights,
      bulleted: true,
    ),
    (
      title: context.l('Next steps', 'Próximos passos'),
      paragraphs: report.nextSteps,
      bulleted: true,
    ),
  ];

  String _message(Object? error) => switch (error) {
    TeamReportFailure.unconfigured => context.l(
      'The report server is not configured for this installation.',
      'O servidor de relatórios ainda não foi configurado nesta instalação.',
    ),
    TeamReportFailure.connection => context.l(
      'Unable to reach the report server. Check your internet connection and try again.',
      'Não foi possível acessar o servidor de relatórios. Verifique a conexão com a internet e tente novamente.',
    ),
    TeamReportFailure.unavailable => context.l(
      'The report service is temporarily unavailable.',
      'O serviço de relatórios está temporariamente indisponível.',
    ),
    TeamReportFailure.busy => context.l(
      'The report limit was reached. Try again later.',
      'O limite de relatórios foi atingido. Tente novamente mais tarde.',
    ),
    TeamReportFailure.rejected => context.l(
      'The match statistics could not be accepted for this report.',
      'As estatísticas da partida não foram aceitas para este relatório.',
    ),
    _ => context.l(
      'Could not generate the report. Try again.',
      'Não foi possível gerar o relatório. Tente novamente.',
    ),
  };

  Future<void> _export(TeamReport report) async {
    setState(() => _exporting = true);
    final sections = _sections(report);
    final caption = context.l(
      'AI-generated team report',
      'Relatório de equipe gerado por IA',
    );
    try {
      final bytes = await renderTeamReportPdf(
        team: widget.team,
        matchDetails: widget.matchDetails,
        sections: sections,
        caption: caption,
      );
      if (!mounted) return;
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'orange-scout-team-report.pdf',
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l(
              'Could not export the PDF.',
              'Não foi possível exportar o PDF.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) => ScoutScaffold(
    tab: ScoutTab.history,
    appBar: AppBar(title: Text(context.l('Team report', 'Relatório do time'))),
    body: FutureBuilder(
      future: _report,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final report = snapshot.data;
        if (report == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_message(snapshot.error), textAlign: TextAlign.center),
                  if (snapshot.error != TeamReportFailure.unconfigured)
                    TextButton(
                      onPressed: () => setState(() => _report = _generate()),
                      child: Text(context.l('Try again', 'Tentar novamente')),
                    ),
                ],
              ),
            ),
          );
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  widget.team,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(widget.matchDetails),
                const SizedBox(height: 8),
                Text(
                  context.l('AI-generated analysis', 'Análise gerada por IA'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _exporting ? null : () => _export(report),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(context.l('Export PDF', 'Exportar PDF')),
                ),
                for (final section in _sections(report))
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            section.title,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(color: ScoutColors.accent),
                          ),
                          for (final paragraph in section.paragraphs)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SelectableText(
                                section.bulleted ? '•  $paragraph' : paragraph,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
