import 'package:flutter/material.dart';

import '../models/forwarder_models.dart';
import '../services/forwarder_controller.dart';
import '../widgets/ui_helpers.dart';

class SourcesScreen extends StatelessWidget {
  final ForwarderController controller;

  const SourcesScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final sources = controller.sources;
    final cursors = controller.state.sourceCursors;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: controller.refreshAll,
        child: sources.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('هیچ کانال مبدایی ثبت نشده است.')),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                itemCount: sources.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final src = sources[idx];
                  final cursorId = cursors[src.id];
                  return Card(
                    child: ListTile(
                      leading: Switch(
                        value: src.enabled,
                        onChanged: controller.isSaving
                            ? null
                            : (val) => _updateSource(
                                  context,
                                  idx,
                                  src.copyWith(enabled: val),
                                ),
                      ),
                      title: Text(
                        src.title.isNotEmpty ? src.title : src.username,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(src.username),
                          ),
                          if (cursorId != null)
                            Text(
                              'آخرین پست بررسی‌شده (Message ID): $cursorId',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          if (src.notes.isNotEmpty)
                            Text(
                              src.notes,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') {
                            _showSourceDialog(context, existing: src, index: idx);
                          } else if (action == 'delete') {
                            _deleteSource(context, idx);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('ویرایش')),
                          PopupMenuItem(value: 'delete', child: Text('حذف')),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: controller.connection.isConfigured
            ? () => _showSourceDialog(context)
            : null,
        icon: const Icon(Icons.add_rounded),
        label: const Text('افزودن کانال مبدا'),
      ),
    );
  }

  Future<void> _updateSource(
    BuildContext context,
    int index,
    SourceChannel updated,
  ) async {
    final next = List<SourceChannel>.from(controller.sources);
    next[index] = updated;
    try {
      await controller.saveSources(next);
      if (context.mounted) showAppSnack(context, 'تغییرات در گیت‌هاب ذخیره شد.');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }

  Future<void> _deleteSource(BuildContext context, int index) async {
    final target = controller.sources[index];
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کانال مبدا'),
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

    final next = List<SourceChannel>.from(controller.sources)..removeAt(index);
    try {
      await controller.saveSources(next);
      if (context.mounted) showAppSnack(context, 'کانال مبدا حذف شد.');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }

  Future<void> _showSourceDialog(
    BuildContext context, {
    SourceChannel? existing,
    int? index,
  }) async {
    final usernameCtrl = TextEditingController(text: existing?.username ?? '');
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final idCtrl = TextEditingController(text: existing?.id ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    bool enabled = existing?.enabled ?? true;

    final saved = await showDialog<SourceChannel>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'افزودن کانال مبدا' : 'ویرایش کانال مبدا'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: usernameCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'آیدی یا یوزرنیم کانال (مثلاً @channel یا -100...)',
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
                    labelText: 'شناسه یکتا (اختیاری - پیش‌فرض از یوزرنیم)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'توضیحات / مجوز صاحب کانال',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  value: enabled,
                  title: const Text('فعال'),
                  onChanged: (v) => setState(() => enabled = v),
                ),
              ],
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
                Navigator.pop(
                  ctx,
                  SourceChannel(
                    id: id,
                    username: uname,
                    title: titleCtrl.text.trim().isNotEmpty
                        ? titleCtrl.text.trim()
                        : uname,
                    enabled: enabled,
                    notes: notesCtrl.text.trim(),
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
    final next = List<SourceChannel>.from(controller.sources);
    if (index != null) {
      next[index] = saved;
    } else {
      next.add(saved);
    }
    try {
      await controller.saveSources(next);
      if (context.mounted) showAppSnack(context, 'فایل sources.json بروزرسانی شد.');
    } catch (e) {
      if (context.mounted) showAppSnack(context, 'خطا: $e', isError: true);
    }
  }
}
