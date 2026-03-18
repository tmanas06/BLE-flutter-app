import 'dart:io';
import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:battery_plus/battery_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// A service class to handle Bluetooth Low Energy (BLE) operations.
class BleService {
  final void Function(String tag, String message, DateTime timestamp)? onLog;

  bool _isForegroundServiceRunning = false;

  BleService({this.onLog}) {
    _log('BLE_SERVICE', 'BleService initialized');
    // We will start the service explicitly after permissions are granted in UI layer
    monitorConnectionStability();
    _startStatusReporting();
  }

  void _log(String tag, String message) {
    final now = DateTime.now();
    if (onLog != null) {
      Future.microtask(() => onLog!.call(tag, message, now));
    }
    developer.log('[$tag] $message');
  }

  /// Starts scanning for BLE devices.
  ///
  /// [timeout] sets the duration for which to scan. Default is 10 seconds.
  /// [androidScanMode] sets the power mode for Android devices.
  /// [filterByDeviceName] filters devices by name.
  /// [filterByDeviceId] filters devices by ID.
  /// [withServices] filters devices by services they offer.
  Future<void> startScan({
    Duration timeout = const Duration(seconds: 10),
    AndroidScanMode androidScanMode = AndroidScanMode.lowPower,
    List<String> filterByDeviceName = const [],
    List<String> filterByDeviceId = const [],
    List<Guid> withServices = const [],
  }) async {
    try {
      _log('BLE_GATT', 'Starting scan...');
      await FlutterBluePlus.startScan(
        androidScanMode: androidScanMode,
        withKeywords: filterByDeviceName,
        withRemoteIds: filterByDeviceId,
        withServices: withServices,
        timeout: timeout,
      );
    } catch (e) {
      _log('ERROR', 'Error starting BLE scan: $e');
      rethrow;
    }
  }

  /// Stops the ongoing BLE scan.
  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (e) {
      _log('ERROR', 'Error stopping BLE scan: $e');
      rethrow;
    }
  }

  /// Returns a stream of scan results.
  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;

  /// Connects to a specified BLE device.
  ///
  /// [device] is the BluetoothDevice to connect to.
  Future<void> connectToDevice(
    BluetoothDevice device, {
    bool autoConnect = false,
  }) async {
    try {
      _log('BLE_GATT', 'Connecting to ${device.remoteId}...');
      await device.connect(
          autoConnect: autoConnect, mtu: autoConnect ? null : 247);

      // Configure the MTU size
      await device.requestMtu(247);
      _log('BLE_GATT', 'Connected to ${device.remoteId}');
    } catch (e) {
      _log('ERROR', 'Error connecting to device: $e');
      rethrow;
    }
  }

  /// Disconnects from a specified BLE device.
  ///
  /// [device] is the BluetoothDevice to disconnect from.
  Future<void> disconnectFromDevice(BluetoothDevice device) async {
    try {
      _log('BLE_GATT', 'Disconnecting from ${device.remoteId}...');
      await device.disconnect();
    } catch (e) {
      _log('ERROR', 'Error disconnecting from device: $e');
      rethrow;
    }
  }

  /// Returns a stream of device state changes.
  ///
  /// [device] is the BluetoothDevice to monitor.
  Stream<BluetoothConnectionState> deviceState(BluetoothDevice device) {
    return device.connectionState;
  }

  /// Discovers services on a connected device.
  ///
  /// [device] is the BluetoothDevice to discover services on.
  Future<List<BluetoothService>> discoverServices(
      BluetoothDevice device) async {
    try {
      return await device.discoverServices();
    } catch (e) {
      _log('ERROR', 'Error discovering services: $e');
      rethrow;
    }
  }

  /// Reads the value of a specified characteristic.
  ///
  /// [characteristic] is the BluetoothCharacteristic to read from.
  Future<List<int>> readCharacteristic(
      BluetoothCharacteristic characteristic) async {
    try {
      return await characteristic.read();
    } catch (e) {
      _log('ERROR', 'Error reading characteristic: $e');
      rethrow;
    }
  }

  /// Writes a value to a specified characteristic.
  ///
  /// [characteristic] is the BluetoothCharacteristic to write to.
  /// [value] is the List<int> to write.
  Future<void> writeCharacteristic(
      BluetoothCharacteristic characteristic, List<int> value) async {
    try {
      await characteristic.write(value, withoutResponse: false);
    } catch (e) {
      _log('ERROR', 'Error writing to characteristic: $e');
      rethrow;
    }
  }

  /// Subscribes to notifications from a characteristic.
  ///
  /// [characteristic] is the BluetoothCharacteristic to subscribe to.
  Future<void> subscribeToCharacteristic(
      BluetoothCharacteristic characteristic) async {
    try {
      await characteristic.setNotifyValue(true);
    } catch (e) {
      _log('ERROR', 'Error subscribing to characteristic: $e');
      rethrow;
    }
  }

  /// Unsubscribes from notifications from a characteristic.
  ///
  /// [characteristic] is the BluetoothCharacteristic to unsubscribe from.
  Future<void> unsubscribeFromCharacteristic(
      BluetoothCharacteristic characteristic) async {
    try {
      await characteristic.setNotifyValue(false);
    } catch (e) {
      _log('ERROR', 'Error unsubscribing from characteristic: $e');
      rethrow;
    }
  }

  /// Returns a stream of characteristic value changes.
  ///
  /// [characteristic] is the BluetoothCharacteristic to monitor.
  Stream<List<int>> characteristicValue(
      BluetoothCharacteristic characteristic) {
    return characteristic.lastValueStream;
  }

  /// Returns a stream of Bluetooth adapter state changes.
  Stream<BluetoothAdapterState> get bluetoothState =>
      FlutterBluePlus.adapterState;

  /// Checks if a device is currently connected.
  ///
  /// [device] is the BluetoothDevice to check.
  Future<bool> isConnected(BluetoothDevice device) async {
    try {
      var connectedDevices = FlutterBluePlus.connectedDevices;
      return connectedDevices.contains(device);
    } catch (e) {
      _log('ERROR', 'Error checking device connection: $e');
      rethrow;
    }
  }

  /// Returns a stream of connection state changes for a device.
  ///
  /// [device] is the BluetoothDevice to monitor.
  Stream<BluetoothConnectionState> connectionState(
      BluetoothDevice device) async* {
    // Emit the initial connection state first
    final connectedDevices = FlutterBluePlus.connectedDevices;
    if (connectedDevices.any((d) => d.remoteId == device.remoteId)) {
      yield BluetoothConnectionState.connected;
    } else {
      yield BluetoothConnectionState.disconnected;
    }

    // Now listen for actual connection state changes
    yield* device.connectionState;
  }

  /// Returns a connected device.
  ///
  /// [deviceId] is the ID of the device to get.
  getConnectedDevice() {
    if (FlutterBluePlus.connectedDevices.isNotEmpty) {
      return FlutterBluePlus.connectedDevices.first;
    } else {
      return null;
    }
  }

  /// Returns whether scanning is in progress.
  ///
  /// [device] is the BluetoothDevice to monitor.
  Stream<bool> isScanning() {
    try {
      return FlutterBluePlus.isScanning;
    } catch (e) {
      _log('ERROR', 'Error checking scan status: $e');
      rethrow;
    }
  }

  // Native MethodChannel for Foreground Service
  static const _nativeChannel =
      MethodChannel('com.rapidcircuitry.ble_tester/ble_service');

  /// Requests all necessary permissions for the 7-hour stability test.
  Future<void> requestAllPermissions() async {
    if (Platform.isAndroid) {
      _log('BLE_SERVICE', 'Requesting all permissions...');
      try {
        final statuses = await [
          Permission.notification,
          Permission.bluetoothScan,
          Permission.bluetoothConnect,
          Permission.location,
          Permission.ignoreBatteryOptimizations,
        ].request();

        if (statuses[Permission.notification]?.isDenied ?? false) {
          _log('ERROR', 'Notification permission denied.');
        }
        if (statuses[Permission.ignoreBatteryOptimizations]?.isDenied ??
            false) {
          _log('ERROR', 'Battery optimization bypass denied.');
        }
      } catch (e) {
        _log('ERROR', 'Error requesting permissions: $e');
      }
    }
  }

  /// Starts the native Android foreground service.
  Future<void> startForegroundService() async {
    try {
      if (_isForegroundServiceRunning) return;

      _log('BLE_SERVICE', 'Starting native foreground service');
      await _nativeChannel.invokeMethod('startService');
      _isForegroundServiceRunning = true;
    } catch (e) {
      _log('ERROR', 'Error starting foreground service: $e');
    }
  }

  /// Stops the native Android foreground service.
  Future<void> stopForegroundService() async {
    try {
      _log('BLE_SERVICE', 'Stopping native foreground service');
      await _nativeChannel.invokeMethod('stopService');
      _isForegroundServiceRunning = false;
    } catch (e) {
      _log('ERROR', 'Error stopping foreground service: $e');
    }
  }

  /// Checks if the native foreground service is currently running.
  Future<bool> isServiceRunning() async {
    try {
      final result =
          await _nativeChannel.invokeMethod<bool>('isServiceRunning');
      return result ?? false;
    } catch (e) {
      _log('ERROR', 'Error checking service status: $e');
      return false;
    }
  }

  /// Returns the device manufacturer (lowercase, e.g. "vivo", "xiaomi").
  Future<String> getDeviceManufacturer() async {
    try {
      final result =
          await _nativeChannel.invokeMethod<String>('getDeviceManufacturer');
      return result ?? 'unknown';
    } catch (e) {
      return 'unknown';
    }
  }

  /// Opens the OEM-specific autostart settings page.
  /// Returns true if the settings page was successfully opened.
  Future<bool> openOemAutostartSettings() async {
    try {
      final result =
          await _nativeChannel.invokeMethod<bool>('openOemAutostartSettings');
      return result ?? false;
    } catch (e) {
      _log('ERROR', 'Error opening OEM autostart settings: $e');
      return false;
    }
  }

  /// Monitors all connection states and manages the foreground service.
  void monitorConnectionStability() {
    Timer.periodic(const Duration(seconds: 30), (timer) async {
      final devices = FlutterBluePlus.connectedDevices;
      if (devices.isNotEmpty && !_isForegroundServiceRunning) {
        startForegroundService();
      }
    });
  }

  /// Starts a periodic status report every 5 minutes.
  void _startStatusReporting() {
    final battery = Battery();
    Timer.periodic(const Duration(minutes: 5), (timer) async {
      final devices = FlutterBluePlus.connectedDevices;
      final state = await FlutterBluePlus.adapterState.first;
      final batteryLevel = await battery.batteryLevel;
      final batteryStatus = await battery.batteryState;

      String statusMsg = 'System Status Report:\n';
      statusMsg += '- Adapter: ${state.name}\n';
      statusMsg += '- Battery: $batteryLevel% (${batteryStatus.name})\n';
      statusMsg +=
          '- Foreground Service: ${_isForegroundServiceRunning ? "ACTIVE" : "INACTIVE"}\n';
      statusMsg += '- Connected Devices: ${devices.length}\n';

      for (var d in devices) {
        statusMsg += '  * ${d.advName} (${d.remoteId})\n';
      }

      _log('STATUS', statusMsg);
    });
  }
}
