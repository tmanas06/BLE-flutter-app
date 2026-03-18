import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import '../widgets/common/custom_snack_bar.dart';

class LogEntry {
  final DateTime timestamp;
  final String tag;
  final String message;

  LogEntry({
    DateTime? timestamp,
    required this.tag,
    required this.message,
  }) : timestamp = timestamp ?? DateTime.now();
}

class LogNotifier extends StateNotifier<List<LogEntry>> {
  LogNotifier() : super([]);

  void log(String tag, String message, {DateTime? timestamp}) {
    state = [
      ...state,
      LogEntry(
        timestamp: timestamp,
        tag: tag,
        message: message,
      ),
    ];
    // Keep only last 1000 logs to prevent memory issues
    if (state.length > 1000) {
      state = state.sublist(state.length - 1000);
    }
  }

  void clear() {
    state = [];
  }

  Future<void> exportLogs() async {
    try {
      if (state.isEmpty) {
        CustomSnackbar.showError('No logs to export.');
        return;
      }

      CustomSnackbar.showSuccess('Preparing logs for export...');

      final csvContent = StringBuffer();
      csvContent.writeln('Timestamp,Tag,Message');

      for (var log in state) {
        final timeStr =
            DateFormat('yyyy-MM-dd h:mm:ss.SSS a').format(log.timestamp);
        // Escape commas and quotes in message
        final escapedMsg = log.message.replaceAll('"', '""');
        csvContent.writeln('$timeStr,${log.tag},"$escapedMsg"');
      }

      final directory = await getTemporaryDirectory();
      final file = File(
          '${directory.path}/ble_logs_${DateTime.now().millisecondsSinceEpoch}.csv');
      await file.writeAsString(csvContent.toString());

      if (!await file.exists()) {
        throw Exception('Failed to create log file.');
      }

      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'BLE Tester Logs Export',
        text: 'Exported logs from BLE Tester app.',
      );
    } catch (e) {
      CustomSnackbar.showError('Failed to export logs: $e');
    }
  }
}

final logProvider = StateNotifierProvider<LogNotifier, List<LogEntry>>((ref) {
  return LogNotifier();
});

final logFilterProvider = StateProvider<String>((ref) => 'ALL');

final filteredLogsProvider = Provider<List<LogEntry>>((ref) {
  final logs = ref.watch(logProvider);
  final filter = ref.watch(logFilterProvider);

  if (filter == 'ALL') {
    return logs;
  }

  return logs.where((log) => log.tag == filter).toList();
});
