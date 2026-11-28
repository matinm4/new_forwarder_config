import 'package:flutter/material.dart';

import '../models/forwarder_models.dart';
import '../services/forwarder_controller.dart';
import '../widgets/ui_helpers.dart';

const _knownProtocols = [
  'vless',
  'vmess',
  'trojan',
  'ss',
  'hy2',
  'tuic',
  'wireguard',
  'singbox',
];

class DestinationsScreen extends StatelessWidget {
  final ForwarderController controller;

  const DestinationsScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final destinations = controller.destinations;
    final hashCounts = controller.state.sentHashCounts;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: controller.refreshAll,
        child: destinations.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('هیچ کانال مقصدی ثبت نشده است.')),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                itemCount: destinations.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final dest = destinations[idx];
                  final sentCount = hashCounts[dest.id] ?? 0;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: ListTile(
                        leading: Switch(
                          value: dest.enabled,
                          onChanged: controller.isSaving
                              ? null
                              : (val) => _updateDestination(
                                    context,
                                    idx,
                                    dest.copyWith(enabled: val),
                                  ),
                        ),
                        title: Text(
                          dest.title.isNotEmpty ? dest.title : dest.username,
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(dest.username),
                            ),
                            Text(
                              'هش‌های یکتای ذخیره‌شده: $sentCount • هر پیام: ${dest.configsPerMessage} کانفیگ',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            if (dest.footerText.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(top: 6),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  dest.footerText,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') {
                              _showDestinationDialog(
                                context,
                                existing: dest,
                                index: idx,
                              );
                            } else if (action == 'delete') {
                              _deleteDestination(context, idx);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('ویرایش')),
                            PopupMenuItem(value: 'delete', child: Text('حذف')),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: controller.connection.isConfigured
            ? () => _showDestinationDialog(context)
            : null,
        icon: const Icon(Icons.add_rounded),
        label: const Text('افزودن کانال مقصد'),
      ),
    );
  }

  Future<void> _updateDestination(
    BuildContext context,
    int index,
    DestinationChannel updated,
  ) async {
    final next = List<DestinationChannel>.from(controller.destinations);
    next[index] = updated;
    try {
      await controller.saveDestinations(next);
      if (context.mounted) showAppSnack(context, 'تغییرات در گیت‌هاب ذخیره شد.');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }

  Future<void> _deleteDestination(BuildContext context, int index) async {
    final target = controller.destinations[index];
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کانال مقصد'),
        content: Text('آیا از حذف "${target.username}" مطمئن هستید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final next = List<DestinationChannel>.from(controller.destinations)
      ..removeAt(index);
    try {
      await controller.saveDestinations(next);
      if (context.mounted) showAppSnack(context, 'کانال مقصد حذف شد.');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }

  Future<void> _showDestinationDialog(
    BuildContext context, {
    DestinationChannel? existing,
    int? index,
  }) async {
    final usernameCtrl = TextEditingController(text: existing?.username ?? '');
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final idCtrl = TextEditingController(text: existing?.id ?? '');
    final footerCtrl = TextEditingController(text: existing?.footerText ?? '');
    final remarkCtrl = TextEditingController(text: existing?.remarkSuffix ?? '');
    final perMsgCtrl = TextEditingController(
      text: '${existing?.configsPerMessage ?? 5}',
    );
    bool enabled = existing?.enabled ?? true;
    bool wrapCode = existing?.wrapInCodeBlock ?? true;
    final selectedProtocols = Set<String>.from(existing?.allowedProtocols ?? []);
    final selectedSources = Set<String>.from(existing?.sourceIds ?? []);

    final saved = await showDialog<DestinationChannel>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(
            existing == null ? 'افزودن کانال مقصد' : 'ویرایش کانال مقصد',
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: usernameCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'آیدی یا یوزرنیم کانال مقصد (@channel یا -100...)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'نام نمایشی',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: idCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'شناسه یکتا (اختیاری)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: footerCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'متن پایانی اختصاصی (آدرس کانال + شعار)',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: remarkCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'برچسب ریمارک مقصد (مثلاً @my_channel - اختیاری)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: perMsgCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'تعداد کانفیگ در هر پیام',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    value: wrapCode,
                    title: const Text('قرار دادن در کدبلاک (کپی آسان)'),
                    onChanged: (v) => setState(() => wrapCode = v),
                  ),
                  SwitchListTile(
                    value: enabled,
                    title: const Text('فعال'),
                    onChanged: (v) => setState(() => enabled = v),
                  ),
                  const Divider(),
                  const Text(
                    'فیلتر پروتکل‌ها (خالی = همه پروتکل‌ها):',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: _knownProtocols.map((p) {
                      final active = selectedProtocols.contains(p);
                      return FilterChip(
                        label: Text(p),
                        selected: active,
                        onSelected: (v) => setState(() {
                          if (v) {
                            selectedProtocols.add(p);
                          } else {
                            selectedProtocols.remove(p);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  if (controller.sources.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'فیلتر کانال‌های مبدا (خالی = همه مبداها):',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: controller.sources.map((s) {
                        final active = selectedSources.contains(s.id);
                        return FilterChip(
                          label: Text(s.title.isNotEmpty ? s.title : s.id),
                          selected: active,
                          onSelected: (v) => setState(() {
                            if (v) {
                              selectedSources.add(s.id);
                            } else {
                              selectedSources.remove(s.id);
                            }
                          }),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () {
                final uname = usernameCtrl.text.trim();
                if (uname.isEmpty) return;
                final id = idCtrl.text.trim().isNotEmpty
                    ? idCtrl.text.trim()
                    : uname.replaceAll('@', '');
                final perMsg = int.tryParse(perMsgCtrl.text.trim()) ?? 5;
                Navigator.pop(
                  ctx,
                  DestinationChannel(
                    id: id,
                    username: uname,
                    title: titleCtrl.text.trim().isNotEmpty
                        ? titleCtrl.text.trim()
                        : uname,
                    enabled: enabled,
                    footerText: footerCtrl.text.trim(),
                    allowedProtocols: selectedProtocols.toList(),
                    sourceIds: selectedSources.toList(),
                    configsPerMessage: perMsg < 1 ? 1 : perMsg,
                    wrapInCodeBlock: wrapCode,
                    remarkSuffix: remarkCtrl.text.trim(),
                  ),
                );
              },
              child: const Text('ذخیره'),
            ),
          ],
        ),
      ),
    );

    if (saved == null) return;
    final next = List<DestinationChannel>.from(controller.destinations);
    if (index != null) {
      next[index] = saved;
    } else {
      next.add(saved);
    }
    try {
      await controller.saveDestinations(next);
      if (context.mounted) {
        showAppSnack(context, 'فایل destinations.json بروزرسانی شد.');
      }
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }
}
