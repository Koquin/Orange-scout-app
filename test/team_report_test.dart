import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:orange_scout/data/team_report.dart';

void main() {
  test('checks server reachability before requesting a report', () async {
    final methods = <String>[];
    final api = TeamReportApi(
      endpoint: 'https://scout.example/service/',
      client: () => MockClient((request) async {
        methods.add(request.method);
        expect(request.url.path, '/service/v1/reports/team');
        if (request.method == 'GET') {
          return http.Response('{"available":true}', 200);
        }
        expect(request.body, '{"locale":"pt-BR"}');
        return http.Response(
          '{"summary":"Resumo","strengths":["Ataque"],"improvements":["Defesa"],'
          '"playerHighlights":["Camisa 7"],"nextSteps":["Treinar passes"]}',
          200,
        );
      }),
    );

    final report = await api.generate({'locale': 'pt-BR'});
    expect(methods, ['GET', 'POST']);
    expect(report.playerHighlights, ['Camisa 7']);
  });

  test('sends no statistics when the server cannot be reached', () async {
    final api = TeamReportApi(
      endpoint: 'https://scout.example',
      client: () => MockClient((request) async {
        expect(request.method, 'GET');
        throw http.ClientException('offline');
      }),
    );
    await expectLater(api.generate({}), throwsA(TeamReportFailure.connection));
  });
}
