import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/log_provider.dart';

class LogsScreen extends ConsumerWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(filteredLogsProvider);
    final currentFilter = ref.watch(logFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Logs'),
        actions: [
          PopupMenuButton<String>(
            icon: Icon(
              Icons.filter_list,
              color: currentFilter != 'ALL' ? Colors.blue : null,
            ),
            onSelected: (String value) {
              ref.read(logFilterProvider.notifier).state = value;
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'ALL',
                child: Text('All Logs'),
              ),
              const PopupMenuItem(
                value: 'BLE_SERVICE',
                child: Text('BLE Service'),
              ),
              const PopupMenuItem(
                value: 'BLE_GATT',
                child: Text('BLE GATT'),
              ),
              const PopupMenuItem(
                value: 'STATUS',
                child: Text('Status Reports'),
              ),
              const PopupMenuItem(
                value: 'ERROR',
                child: Text('Errors'),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.ios_share), // Standard share icon
            onPressed: () {
              ref.read(logProvider.notifier).exportLogs();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              ref.read(logProvider.notifier).clear();
            },
          ),
        ],
      ),
      body: logs.isEmpty
          ? Center(
              child: Text(currentFilter == 'ALL'
                  ? 'No logs recorded yet.'
                  : 'No logs found for "$currentFilter"'))
          : ListView.builder(
              itemCount: logs.length,
              itemBuilder: (context, index) {
                final log = logs[logs.length - 1 - index]; // Show latest first
                return _LogItem(log: log);
              },
            ),
    );
  }
}

class _LogItem extends StatelessWidget {
  final LogEntry log;

  const _LogItem({required this.log});

  Color _getTagColor() {
    switch (log.tag) {
      case 'BLE_SERVICE':
        return Colors.blue;
      case 'BLE_GATT':
        return Colors.green;
      case 'STATUS':
        return Colors.orange;
      case 'ERROR':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('h:mm:ss.SSS a').format(log.timestamp);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '[$timeStr]',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: _getTagColor().withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              log.tag,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: _getTagColor(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              log.message,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
