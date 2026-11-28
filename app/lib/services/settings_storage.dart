import 'package:shared_preferences/shared_preferences.dart';

import '../models/forwarder_models.dart';

class ConnectionStorage {
  static const _kOwner = 'gh_owner';
  static const _kRepo = 'gh_repo';
  static const _kBranch = 'gh_branch';
  static const _kToken = 'gh_token';

  Future<GithubConnection> load() async {
    final prefs = await SharedPreferences.getInstance();
    return GithubConnection(
      owner: prefs.getString(_kOwner) ?? '',
      repo: prefs.getString(_kRepo) ?? '',
      branch: prefs.getString(_kBranch) ?? 'main',
      token: prefs.getString(_kToken) ?? '',
    );
  }

  Future<void> save(GithubConnection conn) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kOwner, conn.owner.trim());
    await prefs.setString(_kRepo, conn.repo.trim());
    await prefs.setString(
      _kBranch,
      conn.branch.trim().isEmpty ? 'main' : conn.branch.trim(),
    );
    await prefs.setString(_kToken, conn.token.trim());
  }
}
