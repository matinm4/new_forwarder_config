import 'package:flutter/material.dart';

import '../models/forwarder_models.dart';
import '../services/forwarder_controller.dart';
import '../widgets/ui_helpers.dart';

class GithubSetupScreen extends StatefulWidget {
  final ForwarderController controller;

  const GithubSetupScreen({super.key, required this.controller});

  @override
  State<GithubSetupScreen> createState() => _GithubSetupScreenState();
}

class _GithubSetupScreenState extends State<GithubSetupScreen> {
  late TextEditingController _ownerCtrl;
  late TextEditingController _repoCtrl;
  late TextEditingController _branchCtrl;
  late TextEditingController _tokenCtrl;
  bool _obscureToken = true;
  bool _testing = false;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    final c = widget.controller.connection;
    _ownerCtrl = TextEditingController(text: c.owner);
    _repoCtrl = TextEditingController(text: c.repo);
    _branchCtrl = TextEditingController(text: c.branch);
    _tokenCtrl = TextEditingController(text: c.token);
  }

  @override
  void dispose() {
    _ownerCtrl.dispose();
    _repoCtrl.dispose();
    _branchCtrl.dispose();
    _tokenCtrl.dispose();
    super.dispose();
  }

  GithubConnection _buildConnection() => GithubConnection(
        owner: _ownerCtrl.text.trim(),
        repo: _repoCtrl.text.trim(),
        branch:
            _branchCtrl.text.trim().isEmpty ? 'main' : _branchCtrl.text.trim(),
        token: _tokenCtrl.text.trim(),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اتصال اپلیکیشن به مخزن گیت‌هاب',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'توکن فقط روی دستگاه خودتان ذخیره می‌شود و هرگز داخل مخزن قرار نمی‌گیرد.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _ownerCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'نام کاربری گیت‌هاب (Owner)',
                    hintText: 'my-username',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _repoCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'نام مخزن (Repository)',
                    hintText: 'new_forwarder_config',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _branchCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'شاخه (Branch)',
                    hintText: 'main',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tokenCtrl,
                  obscureText: _obscureToken,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'GitHub Personal Access Token (PAT)',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureToken
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                      onPressed: () =>
                          setState(() => _obscureToken = !_obscureToken),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _testing ? null : _test,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.verified_user_outlined),
                      label: const Text('تست اتصال'),
                    ),
                    FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('ذخیره و بارگذاری اطلاعات'),
                    ),
                  ],
                ),
                if (_testResult != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _testResult!,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'راهنمای تنظیم گیت‌هاب (چک‌لیست)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                SizedBox(height: 10),
                Text('۱. در مخزن گیت‌هاب، وارد Settings > Secrets and variables > Actions شوید.'),
                SizedBox(height: 4),
                Text('۲. سه سکرت TELEGRAM_API_ID، TELEGRAM_API_HASH و TELEGRAM_SESSION_STRING را بسازید.'),
                SizedBox(height: 4),
                Text('۳. برای اپلیکیشن، یک Fine-grained PAT برای همین مخزن بسازید با دسترسی‌های:'),
                SizedBox(height: 4),
                Text('   • Contents: Read and write (برای ویرایش فایل‌های JSON)'),
                Text('   • Actions: Read and write (برای دکمه اجرای دستی و مشاهده وضعیت)'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _test() async {
    final conn = _buildConnection();
    if (!conn.isConfigured) {
      showAppSnack(context, 'تمام فیلدها را پر کنید.', isError: true);
      return;
    }
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final info = await widget.controller.testConnection(conn);
      setState(() => _testResult = 'اتصال موفق: $info');
    } catch (e) {
      setState(() => _testResult = 'خطا در اتصال: $e');
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    final conn = _buildConnection();
    if (!conn.isConfigured) {
      showAppSnack(context, 'تمام فیلدها را وارد کنید.', isError: true);
      return;
    }
    await widget.controller.saveConnection(conn);
    if (mounted) {
      showAppSnack(context, 'اطلاعات اتصال ذخیره شد و مخزن همگام‌سازی شد.');
    }
  }
}
