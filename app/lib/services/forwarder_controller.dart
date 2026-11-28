import 'package:flutter/foundation.dart';

import '../models/forwarder_models.dart';
import 'github_service.dart';
import 'settings_storage.dart';

class ForwarderController extends ChangeNotifier {
  final ConnectionStorage _storage = ConnectionStorage();

  GithubConnection connection = const GithubConnection(
    owner: '',
    repo: '',
    branch: 'main',
    token: '',
  );

  bool isLoading = false;
  bool isSaving = false;
  bool isTriggering = false;
  String? errorMessage;

  List<SourceChannel> sources = [];
  List<DestinationChannel> destinations = [];
  ForwarderSettings settings = ForwarderSettings.fromJson(const {});
  ForwarderStats stats = ForwarderStats.fromJson(const {});
  ForwarderState state = ForwarderState.fromJson(const {});
  List<WorkflowRunInfo> workflowRuns = [];

  String? _sourcesSha;
  String? _destinationsSha;
  String? _settingsSha;

  GithubService? get _api =>
      connection.isConfigured ? GithubService(connection) : null;

  Future<void> init() async {
    connection = await _storage.load();
    notifyListeners();
    if (connection.isConfigured) {
      await refreshAll();
    }
  }

  Future<void> saveConnection(GithubConnection newConn) async {
    connection = newConn;
    await _storage.save(newConn);
    errorMessage = null;
    notifyListeners();
    if (connection.isConfigured) {
      await refreshAll();
    }
  }

  Future<String> testConnection(GithubConnection candidate) async {
    final api = GithubService(candidate);
    final repoJson = await api.testConnection();
    final fullName = repoJson['full_name']?.toString() ?? '${candidate.owner}/${candidate.repo}';
    final isPrivate = repoJson['private'] == true;
    return '$fullName (${isPrivate ? "Private" : "Public"})';
  }

  Future<void> refreshAll() async {
    final api = _api;
    if (api == null) return;

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        api.readJsonFile('config/sources.json'),
        api.readJsonFile('config/destinations.json'),
        api.readJsonFile('config/settings.json'),
        api.readJsonFile('data/state.json'),
        api.readJsonFile('data/stats.json'),
      ]);

      final sourcesFile = results[0];
      final destsFile = results[1];
      final settingsFile = results[2];
      final stateFile = results[3];
      final statsFile = results[4];

      _sourcesSha = sourcesFile.sha;
      _destinationsSha = destsFile.sha;
      _settingsSha = settingsFile.sha;

      sources = (sourcesFile.data['sources'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(SourceChannel.fromJson)
          .toList();

      destinations = (destsFile.data['destinations'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(DestinationChannel.fromJson)
          .toList();

      settings = ForwarderSettings.fromJson(settingsFile.data);
      state = ForwarderState.fromJson(stateFile.data);
      stats = ForwarderStats.fromJson(statsFile.data);

      try {
        workflowRuns = await api.fetchWorkflowRuns();
      } catch (_) {
        workflowRuns = [];
      }
    } catch (e) {
      errorMessage = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<String> _writeWithRetry(
    GithubService api,
    String path,
    String? currentSha,
    Map<String, dynamic> payload,
    String commitMessage,
  ) async {
    final sha = currentSha ?? (await api.readJsonFile(path)).sha;
    try {
      return await api.writeJsonFile(
        path,
        payload,
        sha: sha,
        commitMessage: commitMessage,
      );
    } on GithubException catch (e) {
      if (e.statusCode != 409) rethrow;
      final fresh = await api.readJsonFile(path);
      return await api.writeJsonFile(
        path,
        payload,
        sha: fresh.sha,
        commitMessage: commitMessage,
      );
    }
  }

  Future<void> saveSources(List<SourceChannel> updated) async {
    final api = _api;
    if (api == null) return;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      _sourcesSha = await _writeWithRetry(
        api,
        'config/sources.json',
        _sourcesSha,
        {'sources': updated.map((e) => e.toJson()).toList()},
        'chore: update source channels via app',
      );
      sources = List.of(updated);
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> saveDestinations(List<DestinationChannel> updated) async {
    final api = _api;
    if (api == null) return;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      _destinationsSha = await _writeWithRetry(
        api,
        'config/destinations.json',
        _destinationsSha,
        {'destinations': updated.map((e) => e.toJson()).toList()},
        'chore: update destination channels via app',
      );
      destinations = List.of(updated);
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> saveSettings(ForwarderSettings updated) async {
    final api = _api;
    if (api == null) return;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      _settingsSha = await _writeWithRetry(
        api,
        'config/settings.json',
        _settingsSha,
        updated.toJson(),
        'chore: update forwarder settings via app',
      );
      settings = updated;
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isSaving = false;
      notifyListeners();
    }
  }

  Future<void> triggerManualRun() async {
    final api = _api;
    if (api == null) return;
    isTriggering = true;
    errorMessage = null;
    notifyListeners();
    try {
      await api.triggerWorkflow(forceRun: true);
      await Future.delayed(const Duration(seconds: 2));
      workflowRuns = await api.fetchWorkflowRuns();
    } catch (e) {
      errorMessage = e.toString();
      rethrow;
    } finally {
      isTriggering = false;
      notifyListeners();
    }
  }
}
