# Flutter BLE IoT - BLE JSON Viewer

A robust, enterprise-grade Flutter application designed for real-time Bluetooth Low Energy (BLE) device monitoring and JSON data visualization. Built with **FlutterBluePlus** and **Riverpod**, this application is optimized for long-term connection stability and high-performance data streaming.

## 🚀 Key Features

- ✅ **Smart Device Scanning**: Discover and filter nearby BLE devices with real-time signal strength (RSSI) updates.
- ✅ **JSON Data Visualization**: Automatically parse and display incoming BLE data as formatted JSON, supporting both UTF-8 and Hexadecimal views.
- ✅ **Long-term Stability**: Integrated Android Foreground Service for 24/7 connection maintenance and status reporting.
- ✅ **Real-time Notifications**: Subscribe to characteristic updates for live telemetry and sensor data streaming.
- ✅ **Automatic MTU Negotiation**: Automatically requests optimal MTU (247 bytes) for high-speed data transfer.
- ✅ **Comprehensive Logging**: Detailed system status reports including battery level, adapter state, and connection stability.

## 🏗️ Architecture

The project follows a clean, reactive architecture:

- **Core Layer**: `BleService` encapsulates all low-level BLE operations, permission handling, and native foreground service integration.
- **State Layer**: Riverpod providers manage the global application state, handling asynchronous streams and device connections efficiently.
- **UI Layer**: Modular screens for scanning, service discovery, and live data visualization with automatic rebuilds on state changes.

## 🔧 Project Structure

```text
lib/
├── core/
│   └── ble/
│       └── ble_service.dart          # BLE logic & Foreground Service
├── providers/
│   └── ble/
│       └── bluetooth_provider.dart   # Riverpod state management
├── screens/
│   ├── scan/
│   │   └── scan_screen.dart          # Device discovery
│   ├── data/
│   │   ├── services_screen.dart      # Service & Characteristic list
│   │   └── view_data_screen.dart     # JSON data visualization
│   └── logs/
│       └── log_screen.dart           # Real-time system logs
├── utils/
│   └── app.constants.dart            # Global configurations
└── widgets/
    └── common/                       # Reusable UI components
```

## 🛠️ Setup & Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/manas/flutter-ble-iot.git
   cd flutter-ble-iot
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Platform Setup**

   **Android**: Ensure necessary permissions are in `AndroidManifest.xml` (already configured for BLE scanning and foreground services).
   **iOS**: `NSBluetoothAlwaysUsageDescription` is required in `Info.plist`.

4. **Run**
   ```bash
   flutter run
   ```

## 🎯 Best Practices

- **Reactive Programming**: Utilizes Streams and Riverpod to ensure the UI is always in sync with the hardware state.
- **Permission Management**: Gracefully handles complex BLE and Location permissions across different Android/iOS versions.
- **Error Handling**: Implements retry logic and user notifications for common BLE connection issues.

---

**Built for the IoT Ecosystem with ❤️ using Flutter**

**Built with ❤️ by Lovely using Flutter, FlutterBluePlus, and Riverpod**

*This README serves as both documentation and educational content for developers learning BLE development in Flutter.*