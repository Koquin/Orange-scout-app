import 'package:flutter_test/flutter_test.dart';
import 'package:orange_scout/data/team_report_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'renders a styled team report with accented text and multiple sections',
    () async {
      final bytes = await renderTeamReportPdf(
        team: 'Tubarões de Natal',
        matchDetails: '2026-12-06 · 3×3 · 21 × 18',
        caption: 'Relatório de equipe gerado por IA',
        sections: [
          (
            title: 'Resumo',
            paragraphs: ['A equipe venceu por 21 a 18.'],
            bulleted: false,
          ),
          for (final title in [
            'Pontos fortes',
            'Pontos a melhorar',
            'Destaques dos jogadores',
            'Próximos passos',
          ])
            (
              title: title,
              paragraphs: [
                'A camisa 7 converteu 4 de 6 arremessos. O aproveitamento foi de 66,7%.',
                'O time somou oito assistências e quatro rebotes ofensivos.',
              ],
              bulleted: true,
            ),
        ],
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    },
  );
}
