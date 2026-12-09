class GithubConnection {
  final String owner;
  final String repo;
  final String branch;
  final String token;

  const GithubConnection({
    required this.owner,
    required this.repo,
    required this.branch,
    required this.token,
  });

  bool get isConfigured =>
      owner.trim().isNotEmpty &&
      repo.trim().isNotEmpty &&
      branch.trim().isNotEmpty &&
      token.trim().isNotEmpty;

  GithubConnection copyWith({
    String? owner,
    String? repo,
    String? branch,
    String? token,
  }) {
    return GithubConnection(
      owner: owner ?? this.owner,
      repo: repo ?? this.repo,
      branch: branch ?? this.branch,
      token: token ?? this.token,
    );
  }
}

class SourceChannel {
  final String id;
  final String username;
  final String title;
  final bool enabled;
  final String notes;

  const SourceChannel({
    required this.id,
    required this.username,
    required this.title,
    required this.enabled,
    required this.notes,
  });

  factory SourceChannel.fromJson(Map<String, dynamic> json) {
    return SourceChannel(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      enabled: json['enabled'] as bool? ?? true,
      notes: (json['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'title': title,
        'enabled': enabled,
        'notes': notes,
      };

  SourceChannel copyWith({
    String? id,
    String? username,
    String? title,
    bool? enabled,
    String? notes,
  }) {
    return SourceChannel(
      id: id ?? this.id,
      username: username ?? this.username,
      title: title ?? this.title,
      enabled: enabled ?? this.enabled,
      notes: notes ?? this.notes,
    );
  }
}

class DestinationChannel {
  final String id;
  final String username;
  final String title;
  final bool enabled;
  final String footerText;
  final List<String> allowedProtocols;
  final List<String> sourceIds;
  final int configsPerMessage;
  final bool wrapInCodeBlock;
  final String remarkSuffix;

  const DestinationChannel({
    required this.id,
    required this.username,
    required this.title,
    required this.enabled,
    required this.footerText,
    required this.allowedProtocols,
    required this.sourceIds,
    required this.configsPerMessage,
    required this.wrapInCodeBlock,
    required this.remarkSuffix,
  });

  factory DestinationChannel.fromJson(Map<String, dynamic> json) {
    return DestinationChannel(
      id: (json['id'] ?? '').toString(),
      username: (json['username'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      enabled: json['enabled'] as bool? ?? true,
      footerText: (json['footer_text'] ?? '').toString(),
      allowedProtocols: (json['allowed_protocols'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      sourceIds: (json['source_ids'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      configsPerMessage: (json['configs_per_message'] as num?)?.toInt() ?? 5,
      wrapInCodeBlock: json['wrap_in_code_block'] as bool? ?? true,
      remarkSuffix: (json['remark_suffix'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'title': title,
        'enabled': enabled,
        'footer_text': footerText,
        'allowed_protocols': allowedProtocols,
        'source_ids': sourceIds,
        'configs_per_message': configsPerMessage,
        'wrap_in_code_block': wrapInCodeBlock,
        'remark_suffix': remarkSuffix,
      };

  DestinationChannel copyWith({
    String? id,
    String? username,
    String? title,
    bool? enabled,
    String? footerText,
    List<String>? allowedProtocols,
    List<String>? sourceIds,
    int? configsPerMessage,
    bool? wrapInCodeBlock,
    String? remarkSuffix,
  }) {
    return DestinationChannel(
      id: id ?? this.id,
      username: username ?? this.username,
      title: title ?? this.title,
      enabled: enabled ?? this.enabled,
      footerText: footerText ?? this.footerText,
      allowedProtocols: allowedProtocols ?? this.allowedProtocols,
      sourceIds: sourceIds ?? this.sourceIds,
      configsPerMessage: configsPerMessage ?? this.configsPerMessage,
      wrapInCodeBlock: wrapInCodeBlock ?? this.wrapInCodeBlock,
      remarkSuffix: remarkSuffix ?? this.remarkSuffix,
    );
  }
}

class ForwarderSettings {
  final bool enabled;
  final int intervalHours;
  final int initialFetchLimit;
  final int maxMessagesPerSourceRun;
  final int maxPostsPerDestinationRun;
  final double delayBetweenMessagesSec;
  final int dedupMaxEntries;
  final bool tcpCheckEnabled;
  final double tcpCheckTimeoutSec;
  final bool extractAttachments;
  final int maxAttachmentSizeKb;
  final bool removeTelegramFromRemark;
  final bool replaceEmptyRemarkWithDest;
  final int maxMessageAgeHours;
  final bool fallbackResendEnabled;
  final int fallbackResendPosts;

  const ForwarderSettings({
    required this.enabled,
    required this.intervalHours,
    required this.initialFetchLimit,
    required this.maxMessagesPerSourceRun,
    required this.maxPostsPerDestinationRun,
    required this.delayBetweenMessagesSec,
    required this.dedupMaxEntries,
    required this.tcpCheckEnabled,
    required this.tcpCheckTimeoutSec,
    required this.extractAttachments,
    required this.maxAttachmentSizeKb,
    required this.removeTelegramFromRemark,
    required this.replaceEmptyRemarkWithDest,
    required this.maxMessageAgeHours,
    required this.fallbackResendEnabled,
    required this.fallbackResendPosts,
  });

  factory ForwarderSettings.fromJson(Map<String, dynamic> json) {
    return ForwarderSettings(
      enabled: json['enabled'] as bool? ?? true,
      intervalHours: (json['interval_hours'] as num?)?.toInt() ?? 3,
      initialFetchLimit: (json['initial_fetch_limit'] as num?)?.toInt() ?? 20,
      maxMessagesPerSourceRun:
          (json['max_messages_per_source_run'] as num?)?.toInt() ?? 100,
      maxPostsPerDestinationRun:
          (json['max_posts_per_destination_run'] as num?)?.toInt() ?? 12,
      delayBetweenMessagesSec:
          (json['delay_between_messages_sec'] as num?)?.toDouble() ?? 3.0,
      dedupMaxEntries: (json['dedup_max_entries'] as num?)?.toInt() ?? 3000,
      tcpCheckEnabled: json['tcp_check_enabled'] as bool? ?? false,
      tcpCheckTimeoutSec:
          (json['tcp_check_timeout_sec'] as num?)?.toDouble() ?? 2.5,
      extractAttachments: json['extract_attachments'] as bool? ?? true,
      maxAttachmentSizeKb:
          (json['max_attachment_size_kb'] as num?)?.toInt() ?? 512,
      removeTelegramFromRemark:
          json['remove_telegram_from_remark'] as bool? ?? true,
      replaceEmptyRemarkWithDest:
          json['replace_empty_remark_with_dest'] as bool? ?? false,
      maxMessageAgeHours:
          (json['max_message_age_hours'] as num?)?.toInt() ?? 48,
      fallbackResendEnabled:
          json['fallback_resend_enabled'] as bool? ?? true,
      fallbackResendPosts:
          (json['fallback_resend_posts'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'interval_hours': intervalHours,
        'initial_fetch_limit': initialFetchLimit,
        'max_messages_per_source_run': maxMessagesPerSourceRun,
        'max_posts_per_destination_run': maxPostsPerDestinationRun,
        'delay_between_messages_sec': delayBetweenMessagesSec,
        'dedup_max_entries': dedupMaxEntries,
        'max_message_age_hours': maxMessageAgeHours,
        'fallback_resend_enabled': fallbackResendEnabled,
        'fallback_resend_posts': fallbackResendPosts,
        'tcp_check_enabled': tcpCheckEnabled,
        'tcp_check_timeout_sec': tcpCheckTimeoutSec,
        'extract_attachments': extractAttachments,
        'max_attachment_size_kb': maxAttachmentSizeKb,
        'remove_telegram_from_remark': removeTelegramFromRemark,
        'replace_empty_remark_with_dest': replaceEmptyRemarkWithDest,
      };

  ForwarderSettings copyWith({
    bool? enabled,
    int? intervalHours,
    int? initialFetchLimit,
    int? maxMessagesPerSourceRun,
    int? maxPostsPerDestinationRun,
    double? delayBetweenMessagesSec,
    int? dedupMaxEntries,
    bool? tcpCheckEnabled,
    double? tcpCheckTimeoutSec,
    bool? extractAttachments,
    int? maxAttachmentSizeKb,
    bool? removeTelegramFromRemark,
    bool? replaceEmptyRemarkWithDest,
    int? maxMessageAgeHours,
    bool? fallbackResendEnabled,
    int? fallbackResendPosts,
  }) {
    return ForwarderSettings(
      enabled: enabled ?? this.enabled,
      intervalHours: intervalHours ?? this.intervalHours,
      initialFetchLimit: initialFetchLimit ?? this.initialFetchLimit,
      maxMessagesPerSourceRun:
          maxMessagesPerSourceRun ?? this.maxMessagesPerSourceRun,
      maxPostsPerDestinationRun:
          maxPostsPerDestinationRun ?? this.maxPostsPerDestinationRun,
      delayBetweenMessagesSec:
          delayBetweenMessagesSec ?? this.delayBetweenMessagesSec,
      dedupMaxEntries: dedupMaxEntries ?? this.dedupMaxEntries,
      tcpCheckEnabled: tcpCheckEnabled ?? this.tcpCheckEnabled,
      tcpCheckTimeoutSec: tcpCheckTimeoutSec ?? this.tcpCheckTimeoutSec,
      extractAttachments: extractAttachments ?? this.extractAttachments,
      maxAttachmentSizeKb: maxAttachmentSizeKb ?? this.maxAttachmentSizeKb,
      removeTelegramFromRemark:
          removeTelegramFromRemark ?? this.removeTelegramFromRemark,
      replaceEmptyRemarkWithDest:
          replaceEmptyRemarkWithDest ?? this.replaceEmptyRemarkWithDest,
      maxMessageAgeHours: maxMessageAgeHours ?? this.maxMessageAgeHours,
      fallbackResendEnabled:
          fallbackResendEnabled ?? this.fallbackResendEnabled,
      fallbackResendPosts: fallbackResendPosts ?? this.fallbackResendPosts,
    );
  }
}

class RunSummary {
  final String? startedAt;
  final String? finishedAt;
  final String status;
  final String? reason;
  final int foundCount;
  final int forwardedCount;
  final int duplicatesSkipped;
  final List<String> errors;

  const RunSummary({
    required this.startedAt,
    required this.finishedAt,
    required this.status,
    required this.reason,
    required this.foundCount,
    required this.forwardedCount,
    required this.duplicatesSkipped,
    required this.errors,
  });

  factory RunSummary.fromJson(Map<String, dynamic> json) {
    return RunSummary(
      startedAt: json['started_at']?.toString(),
      finishedAt: json['finished_at']?.toString(),
      status: (json['status'] ?? 'never_run').toString(),
      reason: json['reason']?.toString(),
      foundCount: (json['found_count'] as num?)?.toInt() ?? 0,
      forwardedCount: (json['forwarded_count'] as num?)?.toInt() ?? 0,
      duplicatesSkipped: (json['duplicates_skipped'] as num?)?.toInt() ?? 0,
      errors: (json['errors'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class RecentConfigItem {
  final String protocol;
  final String host;
  final int? port;
  final String destination;
  final String hash;
  final String preview;
  final String sentAt;

  const RecentConfigItem({
    required this.protocol,
    required this.host,
    required this.port,
    required this.destination,
    required this.hash,
    required this.preview,
    required this.sentAt,
  });

  factory RecentConfigItem.fromJson(Map<String, dynamic> json) {
    return RecentConfigItem(
      protocol: (json['protocol'] ?? '').toString(),
      host: (json['host'] ?? '').toString(),
      port: (json['port'] as num?)?.toInt(),
      destination: (json['destination'] ?? '').toString(),
      hash: (json['hash'] ?? '').toString(),
      preview: (json['preview'] ?? '').toString(),
      sentAt: (json['sent_at'] ?? '').toString(),
    );
  }
}

class ForwarderStats {
  final int totalFound;
  final int totalForwarded;
  final int totalDuplicatesSkipped;
  final int totalInvalidOrOfflineSkipped;
  final RunSummary lastRun;
  final List<RunSummary> runHistory;
  final List<RecentConfigItem> recentConfigs;

  const ForwarderStats({
    required this.totalFound,
    required this.totalForwarded,
    required this.totalDuplicatesSkipped,
    required this.totalInvalidOrOfflineSkipped,
    required this.lastRun,
    required this.runHistory,
    required this.recentConfigs,
  });

  factory ForwarderStats.fromJson(Map<String, dynamic> json) {
    return ForwarderStats(
      totalFound: (json['total_found'] as num?)?.toInt() ?? 0,
      totalForwarded: (json['total_forwarded'] as num?)?.toInt() ?? 0,
      totalDuplicatesSkipped:
          (json['total_duplicates_skipped'] as num?)?.toInt() ?? 0,
      totalInvalidOrOfflineSkipped:
          (json['total_invalid_or_offline_skipped'] as num?)?.toInt() ?? 0,
      lastRun: RunSummary.fromJson(
        (json['last_run'] as Map<String, dynamic>?) ?? const {},
      ),
      runHistory: (json['run_history'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(RunSummary.fromJson)
          .toList(),
      recentConfigs: (json['recent_configs'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(RecentConfigItem.fromJson)
          .toList(),
    );
  }
}

class ForwarderState {
  final String? lastCheckAt;
  final Map<String, int> sourceCursors;
  final Map<String, int> sentHashCounts;

  const ForwarderState({
    required this.lastCheckAt,
    required this.sourceCursors,
    required this.sentHashCounts,
  });

  factory ForwarderState.fromJson(Map<String, dynamic> json) {
    final rawCursors =
        (json['source_cursors'] as Map<String, dynamic>?) ?? const {};
    final rawHashes =
        (json['sent_hashes'] as Map<String, dynamic>?) ?? const {};
    return ForwarderState(
      lastCheckAt: json['last_check_at']?.toString(),
      sourceCursors: rawCursors.map(
        (k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0),
      ),
      sentHashCounts: rawHashes.map(
        (k, v) => MapEntry(k, v is List ? v.length : 0),
      ),
    );
  }
}

class WorkflowRunInfo {
  final int id;
  final String status;
  final String? conclusion;
  final String createdAt;
  final String event;

  const WorkflowRunInfo({
    required this.id,
    required this.status,
    required this.conclusion,
    required this.createdAt,
    required this.event,
  });

  factory WorkflowRunInfo.fromJson(Map<String, dynamic> json) {
    return WorkflowRunInfo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? '').toString(),
      conclusion: json['conclusion']?.toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      event: (json['event'] ?? '').toString(),
    );
  }
}
