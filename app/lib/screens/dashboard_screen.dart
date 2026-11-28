import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/forwarder_models.dart';
import '../services/forwarder_controller.dart';
import '../widgets/ui_helpers.dart';

class DashboardScreen extends StatelessWidget {
  final ForwarderController controller;
  final VoidCallback onOpenSetup;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onOpenSetup,
  });

  @override
  Widget build(BuildContext context) {
    if (!controller.connection.isConfigured) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.link_off_rounded,
                    size: 56,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'اتصال به مخزن گیت‌هاب هنوز تنظیم نشده است',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'برای مشاهده آمار، مدیریت کانال‌ها و اجرای دستی ربات، ابتدا اطلاعات مخزن گیت‌هاب و توکن PAT را وارد کنید.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onOpenSetup,
                    icon: const Icon(Icons.settings_rounded),
                    label: const Text('تنظیم اتصال گیت‌هاب'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final stats = controller.stats;
    final lastRun = stats.lastRun;
    final nextCheckLabel = _computeNextCheckLabel(
      controller.state.lastCheckAt,
      controller.settings.intervalHours,
      controller.settings.enabled,
    );

    return RefreshIndicator(
      onRefresh: controller.refreshAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (controller.errorMessage != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              margin: const EdgeInsets.only(bottom: 16),
              child: ListTile(
                leading: Icon(
                  Icons.error_outline,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
                title: Text(
                  controller.errorMessage!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),

          // Action Header Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            controller.settings.enabled
                                ? Icons.bolt_rounded
                                : Icons.pause_circle_outline_rounded,
                            color: controller.settings.enabled
                                ? Colors.green
                                : Colors.orange,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            controller.settings.enabled
                                ? 'ربات فعال (هر ${controller.settings.intervalHours} ساعت)'
                                : 'ربات موقتاً متوقف است',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'آخرین بررسی: ${formatIsoDateTime(controller.state.lastCheckAt)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        'بررسی بعدی: $nextCheckLabel',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            controller.isLoading ? null : controller.refreshAll,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('بروزرسانی'),
                      ),
                      FilledButton.icon(
                        onPressed: controller.isTriggering
                            ? null
                            : () async {
                                try {
                                  await controller.triggerManualRun();
                                  if (context.mounted) {
                                    showAppSnack(
                                      context,
                                      'درخواست اجرای دستی به GitHub Actions ارسال شد.',
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    showAppSnack(
                                      context,
                                      'خطا در اجرای اکشن: $e',
                                      isError: true,
                                    );
                                  }
                                }
                              },
                        icon: controller.isTriggering
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.play_arrow_rounded),
                        label: const Text('اجرای دستی الان'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Stat Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth > 720 ? 4 : 2;
              return GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: constraints.maxWidth > 720 ? 1.8 : 1.5,
                children: [
                  _StatCard(
                    title: 'کل کانفیگ یافت‌شده',
                    value: '${stats.totalFound}',
                    icon: Icons.travel_explore_rounded,
                    color: Colors.blue,
                  ),
                  _StatCard(
                    title: 'کل ارسال‌شده',
                    value: '${stats.totalForwarded}',
                    icon: Icons.send_rounded,
                    color: Colors.green,
                  ),
                  _StatCard(
                    title: 'تکراری حذف‌شده',
                    value: '${stats.totalDuplicatesSkipped}',
                    icon: Icons.filter_alt_rounded,
                    color: Colors.orange,
                  ),
                  _StatCard(
                    title: 'نامعتبر / آفلاین',
                    value: '${stats.totalInvalidOrOfflineSkipped}',
                    icon: Icons.block_rounded,
                    color: Colors.redAccent,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Last Run Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.analytics_outlined),
                      const SizedBox(width: 8),
                      Text(
                        'نتیجه آخرین اجرا',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      _StatusChip(status: lastRun.status),
                    ],
                  ),
                  const Divider(height: 20),
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: [
                      Text('یافت‌شده: ${lastRun.foundCount}'),
                      Text('ارسال‌شده: ${lastRun.forwardedCount}'),
                      Text('تکراری: ${lastRun.duplicatesSkipped}'),
                      Text('زمان پایان: ${formatIsoDateTime(lastRun.finishedAt)}'),
                    ],
                  ),
                  if (lastRun.errors.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'خطاهای ثبت‌شده:',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    ...lastRun.errors.map(
                      (err) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '• $err',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // GitHub Actions Runs
          if (controller.workflowRuns.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'وضعیت اخیر GitHub Actions',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    ...controller.workflowRuns.map(
                      (run) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: _WorkflowIcon(
                          status: run.status,
                          conclusion: run.conclusion,
                        ),
                        title: Text(
                          'Run #${run.id} (${run.event})',
                          style: const TextStyle(fontSize: 13),
                        ),
                        subtitle: Text(
                          formatIsoDateTime(run.createdAt),
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Text(
                          run.conclusion ?? run.status,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Recent Configs
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'آخرین کانفیگ‌های ارسال‌شده (${stats.recentConfigs.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (stats.recentConfigs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('هنوز کانفیگی ارسال نشده است.'),
                    )
                  else
                    ...stats.recentConfigs.take(25).map(
                          (item) => _RecentConfigTile(item: item),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _computeNextCheckLabel(
    String? lastCheckAt,
    int intervalHours,
    bool enabled,
  ) {
    if (!enabled) return 'غیرفعال';
    if (lastCheckAt == null || lastCheckAt.isEmpty) return 'در اولین اجرای ساعت آینده';
    final dt = DateTime.tryParse(lastCheckAt)?.toLocal();
    if (dt == null) return 'نامشخص';
    final next = dt.add(Duration(hours: intervalHours));
    return formatIsoDateTime(next.toIso8601String());
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: color.withValues(alpha: 0.14),
                  child: Icon(icon, size: 18, color: color),
                ),
                const Spacer(),
                Text(
                  value,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            Text(
              title,
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status) {
      case 'success':
        color = Colors.green;
        label = 'موفق';
      case 'partial_error':
        color = Colors.orange;
        label = 'خطای جزئی';
      case 'error':
        color = Colors.red;
        label = 'خطا';
      case 'idle':
        color = Colors.blueGrey;
        label = 'بدون کانال فعال';
      default:
        color = Colors.grey;
        label = 'اجرا نشده';
    }
    return Chip(
      label: Text(label, style: TextStyle(color: color, fontSize: 12)),
      side: BorderSide(color: color.withValues(alpha: 0.5)),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _WorkflowIcon extends StatelessWidget {
  final String status;
  final String? conclusion;

  const _WorkflowIcon({required this.status, required this.conclusion});

  @override
  Widget build(BuildContext context) {
    if (status == 'in_progress' || status == 'queued') {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (conclusion == 'success') {
      return const Icon(Icons.check_circle_rounded, color: Colors.green);
    }
    if (conclusion == 'failure') {
      return const Icon(Icons.cancel_rounded, color: Colors.red);
    }
    return const Icon(Icons.schedule_rounded, color: Colors.grey);
  }
}

class _RecentConfigTile extends StatelessWidget {
  final RecentConfigItem item;

  const _RecentConfigTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final endpoint = item.host.isNotEmpty
        ? '${item.host}${item.port != null ? ":${item.port}" : ""}'
        : item.hash;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Chip(
        label: Text(
          item.protocol.toUpperCase(),
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        visualDensity: VisualDensity.compact,
      ),
      title: Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          endpoint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
        ),
      ),
      subtitle: Text(
        'مقصد: ${item.destination} • ${formatIsoDateTime(item.sentAt)}',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: IconButton(
        tooltip: 'کپی پیش‌نمایش کانفیگ',
        icon: const Icon(Icons.copy_rounded, size: 18),
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: item.preview));
          if (context.mounted) {
            showAppSnack(context, 'کانفیگ در کلیپ‌بورد کپی شد.');
          }
        },
      ),
    );
  }
}
