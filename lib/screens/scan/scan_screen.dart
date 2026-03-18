import 'dart:io';
import 'package:ble_tester/screens/scan/widgets/connection_button.dart';
import 'package:ble_tester/utils/app.constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/ble/bluetooth_provider.dart';
import '../logs/logs_screen.dart';
import '../../providers/battery_provider.dart';

class BleTester extends ConsumerStatefulWidget {
  const BleTester({super.key});

  @override
  ConsumerState<BleTester> createState() => _BleTesterState();
}

class _BleTesterState extends ConsumerState<BleTester> {
  bool _showOemBanner = false;
  String _manufacturer = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ble = ref.read(bleServiceProvider);

      // 1. Request all permissions
      await ble.requestAllPermissions();

      // 2. Start the custom foreground service
      await ble.startForegroundService();

      // 3. Start BLE scan
      ble.startScan();

      // 4. Check if we need to show OEM autostart guidance
      if (Platform.isAndroid) {
        _manufacturer = await ble.getDeviceManufacturer();
        final needsGuidance = [
          'vivo',
          'oppo',
          'realme',
          'xiaomi',
          'redmi',
          'huawei',
          'honor'
        ].any((oem) => _manufacturer.contains(oem));

        if (needsGuidance) {
          final prefs = await SharedPreferences.getInstance();
          final dismissed = prefs.getBool('oem_banner_dismissed') ?? false;
          if (!dismissed && mounted) {
            setState(() => _showOemBanner = true);
          }
        }
      }
    });
  }

  Future<void> _dismissOemBanner() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('oem_banner_dismissed', true);
    if (mounted) setState(() => _showOemBanner = false);
  }

  Future<void> _openOemSettings() async {
    final ble = ref.read(bleServiceProvider);
    final opened = await ble.openOemAutostartSettings();
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Could not open settings. Please enable Autostart manually in Settings → Apps.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scanResults = ref.watch(scanResultsProvider);
    final bluetoothState = ref.watch(bluetoothStateProvider);
    final isCurrentlyScanning = ref.watch(isScanning);
    final bleService = ref.watch(bleServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('BLE Tester'),
        actions: [
          (() {
            final info = ref.watch(batteryProvider);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                children: [
                  Icon(
                    info.level > 20 ? Icons.battery_full : Icons.battery_alert,
                    size: 16,
                    color: info.level > 20 ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${info.level}%',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            );
          })(),
          IconButton(
            icon: const Icon(Icons.terminal),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => const LogsScreen()),
              );
            },
          ),
          bluetoothState.when(
            data: (state) => Padding(
              padding: const EdgeInsets.all(8.0),
              child: Icon(
                Icons.bluetooth,
                color: state == BluetoothAdapterState.on
                    ? Colors.blue
                    : Colors.grey,
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) =>
                const Icon(Icons.bluetooth_disabled, color: Colors.red),
          ),
        ],
      ),
      body: Column(
        children: [
          // OEM Autostart Guidance Banner
          if (_showOemBanner)
            MaterialBanner(
              padding: const EdgeInsets.all(12),
              backgroundColor: Colors.amber.shade50,
              leading:
                  const Icon(Icons.warning_amber_rounded, color: Colors.orange),
              content: Text(
                'Your ${_manufacturer.toUpperCase()} device may stop background monitoring. '
                'Please enable Autostart and unrestricted battery for this app.',
                style: const TextStyle(fontSize: 13),
              ),
              actions: [
                TextButton(
                  onPressed: _dismissOemBanner,
                  child: const Text('DISMISS'),
                ),
                FilledButton.icon(
                  onPressed: _openOemSettings,
                  icon: const Icon(Icons.settings, size: 16),
                  label: const Text('OPEN SETTINGS'),
                ),
              ],
            ),
          Expanded(
            child: scanResults.when(
              data: (devices) => ListView.builder(
                itemCount: devices.length,
                itemBuilder: (context, index) {
                  final device = devices[index].device;
                  if (device.advName.isEmpty) return const SizedBox.shrink();
                  return ListTile(
                    title: Text(device.advName),
                    subtitle: Text(device.remoteId.toString()),
                    trailing: ConnectionButton(device: device),
                    onTap: () {},
                  );
                },
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Text('Error: $error'),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        label: const Text('Scan'),
        onPressed: () {
          if (isCurrentlyScanning.value == true) {
            bleService.stopScan();
          } else {
            bleService.startScan();
          }
        },
        icon: isCurrentlyScanning.when(
          data: (scanning) => scanning
              ? SizedBox(
                  height: AppConstants.spinnerSize,
                  width: AppConstants.spinnerSize,
                  child: CircularProgressIndicator())
              : Icon(Icons.search),
          loading: () => const CircularProgressIndicator(),
          error: (_, __) => const Icon(Icons.error),
        ),
      ),
    );
  }
}
