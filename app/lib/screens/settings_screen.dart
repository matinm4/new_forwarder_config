import 'package:flutter/material.dart';

import '../models/forwarder_models.dart';
import '../services/forwarder_controller.dart';
import '../widgets/ui_helpers.dart';

class SettingsScreen extends StatefulWidget {
  final ForwarderController controller;

  const SettingsScreen({super.key, required this.controller});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _enabled;
  late int _intervalHours;
  final TextEditingController _initialFetchCtrl = TextEditingController();
  final TextEditingController _maxMsgPerSourceCtrl = TextEditingController();
  final TextEditingController _maxPostsDestCtrl = TextEditingController();
  final TextEditingController _delayCtrl = TextEditingController();
  final TextEditingController _dedupMaxCtrl = TextEditingController();
  final TextEditingController _maxAgeHoursCtrl = TextEditingController();
  final TextEditingController _fallbackPostsCtrl = TextEditingController();
  late bool _tcpCheck;
  late bool _extractAttachments;
  late bool _removeTelegramFromRemark;
  late bool _replaceEmptyRemarkWithDest;
  late bool _fallbackResendEnabled;

  @override
  void initState() {
    super.initState();
    _syncFromModel(widget.controller.settings);
    widget.controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() => _syncFromModel(widget.controller.settings));
  }

  void _syncFromModel(ForwarderSettings s) {
    _enabled = s.enabled;
    _intervalHours = s.intervalHours;
    _initialFetchCtrl.text = '${s.initialFetchLimit}';
    _maxMsgPerSourceCtrl.text = '${s.maxMessagesPerSourceRun}';
    _maxPostsDestCtrl.text = '${s.maxPostsPerDestinationRun}';
    _delayCtrl.text = '${s.delayBetweenMessagesSec}';
    _dedupMaxCtrl.text = '${s.dedupMaxEntries}';
    _maxAgeHoursCtrl.text = '${s.maxMessageAgeHours}';
    _fallbackPostsCtrl.text = '${s.fallbackResendPosts}';
    _tcpCheck = s.tcpCheckEnabled;
    _extractAttachments = s.extractAttachments;
    _removeTelegramFromRemark = s.removeTelegramFromRemark;
    _replaceEmptyRemarkWithDest = s.replaceEmptyRemarkWithDest;
    _fallbackResendEnabled = s.fallbackResendEnabled;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _initialFetchCtrl.dispose();
    _maxMsgPerSourceCtrl.dispose();
    _maxPostsDestCtrl.dispose();
    _delayCtrl.dispose();
    _dedupMaxCtrl.dispose();
    _maxAgeHoursCtrl.dispose();
    _fallbackPostsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final presets = [1, 2, 3, 4, 6, 8, 12, 24];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('فعال بودن ربات در GitHub Actions'),
                  subtitle: const Text(
                    'در صورت خاموش بودن، اکشن زمان‌بندی‌شده هیچ کانفیگی ارسال نمی‌کند.',
                  ),
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
                const Divider(),
                Text(
                  'بازه زمانی بررسی خودکار (ساعت)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: presets.map((h) {
                    return ChoiceChip(
                      label: Text('هر $h ساعت'),
                      selected: _intervalHours == h,
                      onSelected: (_) => setState(() => _intervalHours = h),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'پاکسازی و استخراج',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('حذف آدرس و یوزرنیم تلگرامی از ریمارک'),
                  value: _removeTelegramFromRemark,
                  onChanged: (v) =>
                      setState(() => _removeTelegramFromRemark = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('جایگزینی فقط در صورت خالی بودن ریمارک'),
                  subtitle: const Text(
                    'اگر فعال باشد، برچسب مقصد فقط به کانفیگ‌های بدون ریمارک اضافه می‌شود.',
                  ),
                  value: _replaceEmptyRemarkWithDest,
                  onChanged: (v) =>
                      setState(() => _replaceEmptyRemarkWithDest = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('استخراج از فایل‌های ضمیمه (.txt / .json)'),
                  value: _extractAttachments,
                  onChanged: (v) => setState(() => _extractAttachments = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تست اتصال TCP سرور قبل از ارسال'),
                  subtitle: const Text(
                    'کانفیگ‌هایی که پورت سرورشان از سرور گیت‌هاب پاسخ ندهد رد می‌شوند.',
                  ),
                  value: _tcpCheck,
                  onChanged: (v) => setState(() => _tcpCheck = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'محدودیت‌ها و حافظه JSON',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _initialFetchCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'تعداد پست بررسی در اولین اجرای کانال جدید',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _maxMsgPerSourceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'حداکثر پیام جدید از هر مبدا در هر اجرا',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _maxPostsDestCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'حداکثر پست ارسالی به هر مقصد در هر اجرا',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _delayCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'تاخیر بین ارسال پیام‌ها (ثانیه - ضد FloodWait)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('ارسال مجدد آخرین کانفیگ‌ها در نبود کانفیگ جدید'),
                  subtitle: const Text(
                    'اگر مبداهای یک مقصد کانفیگ جدیدی در بازه مجاز نداشتند، جدیدترین کانفیگ‌های آخر دوباره ارسال شوند.',
                  ),
                  value: _fallbackResendEnabled,
                  onChanged: (v) => setState(() => _fallbackResendEnabled = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _maxAgeHoursCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'حداکثر عمر پیام مبدا (ساعت - مثلاً 48 برای دو روز)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _fallbackPostsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'تعداد پست ارسال مجدد در حالت نبود کانفیگ جدید',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _dedupMaxCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'حداکثر هش ذخیره شده در حافظه تکراری‌ها (به ازای هر مقصد)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: (!widget.controller.connection.isConfigured ||
                  widget.controller.isSaving)
              ? null
              : _save,
          icon: widget.controller.isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_rounded),
          label: const Text('ذخیره تنظیمات در گیت‌هاب'),
        ),
      ],
    );
  }

  Future<void> _save() async {
    final base = widget.controller.settings;
    final updated = base.copyWith(
      enabled: _enabled,
      intervalHours: _intervalHours,
      initialFetchLimit: int.tryParse(_initialFetchCtrl.text.trim()) ?? 20,
      maxMessagesPerSourceRun:
          int.tryParse(_maxMsgPerSourceCtrl.text.trim()) ?? 100,
      maxPostsPerDestinationRun:
          int.tryParse(_maxPostsDestCtrl.text.trim()) ?? 12,
      delayBetweenMessagesSec: double.tryParse(_delayCtrl.text.trim()) ?? 3.0,
      dedupMaxEntries: int.tryParse(_dedupMaxCtrl.text.trim()) ?? 3000,
      maxMessageAgeHours: int.tryParse(_maxAgeHoursCtrl.text.trim()) ?? 48,
      fallbackResendEnabled: _fallbackResendEnabled,
      fallbackResendPosts: int.tryParse(_fallbackPostsCtrl.text.trim()) ?? 1,
      tcpCheckEnabled: _tcpCheck,
      extractAttachments: _extractAttachments,
      removeTelegramFromRemark: _removeTelegramFromRemark,
      replaceEmptyRemarkWithDest: _replaceEmptyRemarkWithDest,
    );

    try {
      await widget.controller.saveSettings(updated);
      if (mounted) showAppSnack(context, 'تنظیمات با موفقیت در گیت‌هاب ذخیره شد.');
    } catch (e) {
      if (mounted) showAppSnack(context, 'خطا در ذخیره تنظیمات: $e', isError: true);
    }
  }
}
