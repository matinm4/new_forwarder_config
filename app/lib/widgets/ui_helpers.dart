import 'package:flutter/material.dart';

String formatIsoDateTime(String? iso) {
  if (iso == null || iso.isEmpty) return 'ثبت نشده';
  final dt = DateTime.tryParse(iso)?.toLocal();
  if (dt == null) return iso;
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '$y-$m-$d  $hh:$mm';
}

void showAppSnack(BuildContext context, String message, {bool isError = false}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      behavior: SnackBarBehavior.floating,
    ),
  );
}
