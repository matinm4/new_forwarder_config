import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/forwarder_models.dart';

class GithubFileResult {
  final Map<String, dynamic> data;
  final String sha;

  const GithubFileResult({required this.data, required this.sha});
}

class GithubException implements Exception {
  final int statusCode;
  final String message;

  const GithubException(this.statusCode, this.message);

  @override
  String toString() => 'GitHub API ($statusCode): $message';
}

class GithubService {
  final GithubConnection connection;
  final http.Client _client;

  GithubService(this.connection, {http.Client? client})
      : _client = client ?? http.Client();

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${connection.token.trim()}',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'Content-Type': 'application/json',
      };

  Uri _repoUri(String suffix) {
    final owner = Uri.encodeComponent(connection.owner.trim());
    final repo = Uri.encodeComponent(connection.repo.trim());
    return Uri.parse('https://api.github.com/repos/$owner/$repo$suffix');
  }

  void _ensureSuccess(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    String msg = res.reasonPhrase ?? 'Unknown error';
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic> && decoded['message'] != null) {
        msg = decoded['message'].toString();
      }
    } catch (_) {}
    throw GithubException(res.statusCode, msg);
  }

  Future<Map<String, dynamic>> testConnection() async {
    final res = await _client.get(_repoUri(''), headers: _headers);
    _ensureSuccess(res);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<GithubFileResult> readJsonFile(String path) async {
    final branch = Uri.encodeQueryComponent(connection.branch.trim());
    final res = await _client.get(
      _repoUri('/contents/$path?ref=$branch'),
      headers: _headers,
    );
    _ensureSuccess(res);
    final payload = jsonDecode(res.body) as Map<String, dynamic>;
    final rawB64 =
        (payload['content'] as String? ?? '').replaceAll(RegExp(r'\s+'), '');
    final text = utf8.decode(base64Decode(rawB64));
    final parsed = jsonDecode(text) as Map<String, dynamic>;
    return GithubFileResult(
      data: parsed,
      sha: (payload['sha'] ?? '').toString(),
    );
  }

  Future<String> writeJsonFile(
    String path,
    Map<String, dynamic> data, {
    required String sha,
    required String commitMessage,
  }) async {
    final pretty = '${const JsonEncoder.withIndent('  ').convert(data)}\n';
    final encoded = base64Encode(utf8.encode(pretty));

    final res = await _client.put(
      _repoUri('/contents/$path'),
      headers: _headers,
      body: jsonEncode({
        'message': commitMessage,
        'content': encoded,
        'sha': sha,
        'branch': connection.branch.trim(),
      }),
    );
    _ensureSuccess(res);
    final respJson = jsonDecode(res.body) as Map<String, dynamic>;
    final contentObj = respJson['content'] as Map<String, dynamic>?;
    return (contentObj?['sha'] ?? '').toString();
  }

  Future<void> triggerWorkflow({
    String workflowFile = 'forwarder.yml',
    bool forceRun = true,
  }) async {
    final res = await _client.post(
      _repoUri('/actions/workflows/$workflowFile/dispatches'),
      headers: _headers,
      body: jsonEncode({
        'ref': connection.branch.trim(),
        'inputs': {'force_run': forceRun ? 'true' : 'false'},
      }),
    );
    _ensureSuccess(res);
  }

  Future<List<WorkflowRunInfo>> fetchWorkflowRuns({
    String workflowFile = 'forwarder.yml',
    int perPage = 5,
  }) async {
    final res = await _client.get(
      _repoUri('/actions/workflows/$workflowFile/runs?per_page=$perPage'),
      headers: _headers,
    );
    _ensureSuccess(res);
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final runs = decoded['workflow_runs'] as List<dynamic>? ?? const [];
    return runs
        .whereType<Map<String, dynamic>>()
        .map(WorkflowRunInfo.fromJson)
        .toList();
  }
}
