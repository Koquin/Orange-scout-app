import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class TeamReport {
  const TeamReport({
    required this.summary,
    required this.strengths,
    required this.improvements,
    required this.playerHighlights,
    required this.nextSteps,
  });

  factory TeamReport.fromJson(Map<String, dynamic> json) => TeamReport(
    summary: json['summary'] as String,
    strengths: List<String>.from(json['strengths'] as List),
    improvements: List<String>.from(json['improvements'] as List),
    playerHighlights: List<String>.from(json['playerHighlights'] as List),
    nextSteps: List<String>.from(json['nextSteps'] as List),
  );

  final String summary;
  final List<String> strengths;
  final List<String> improvements;
  final List<String> playerHighlights;
  final List<String> nextSteps;
}

enum TeamReportFailure implements Exception {
  unconfigured,
  connection,
  unavailable,
  busy,
  rejected,
  generation,
}

class TeamReportApi {
  static const _endpoint = String.fromEnvironment(
    'REPORT_API_URL',
    defaultValue: String.fromEnvironment('SYNC_API_URL'),
  );

  TeamReportApi({String endpoint = _endpoint, http.Client Function()? client})
    : _base = Uri.tryParse(endpoint),
      _client = client ?? http.Client.new;

  final Uri? _base;
  final http.Client Function() _client;

  Future<TeamReport> generate(Map<String, Object> payload) async {
    final base = _base;
    if (base == null ||
        base.scheme != 'https' ||
        base.host.isEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        base.userInfo.isNotEmpty) {
      throw TeamReportFailure.unconfigured;
    }

    final path = base.path.replaceFirst(RegExp(r'/+$'), '');
    final endpoint = base.replace(path: '$path/v1/reports/team');
    final client = _client();
    try {
      final status = await client
          .get(endpoint)
          .timeout(const Duration(seconds: 5));
      if (status.statusCode != 200 ||
          (jsonDecode(status.body) as Map)['available'] != true) {
        throw TeamReportFailure.unavailable;
      }

      final response = await client
          .post(
            endpoint,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 55));
      switch (response.statusCode) {
        case 200:
          return TeamReport.fromJson(
            jsonDecode(response.body) as Map<String, dynamic>,
          );
        case 400:
        case 413:
          throw TeamReportFailure.rejected;
        case 429:
          throw TeamReportFailure.busy;
        case 503:
          throw TeamReportFailure.unavailable;
        default:
          throw TeamReportFailure.generation;
      }
    } on TimeoutException {
      throw TeamReportFailure.connection;
    } on http.ClientException {
      throw TeamReportFailure.connection;
    } on FormatException {
      throw TeamReportFailure.generation;
    } on TypeError {
      throw TeamReportFailure.generation;
    } finally {
      client.close();
    }
  }
}
