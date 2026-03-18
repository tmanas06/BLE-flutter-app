import 'dart:async';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BatteryStateInfo {
  final int level;
  final BatteryState state;

  BatteryStateInfo({required this.level, required this.state});
}

class BatteryNotifier extends StateNotifier<BatteryStateInfo> {
  final Battery _battery = Battery();
  StreamSubscription? _subscription;

  BatteryNotifier()
      : super(BatteryStateInfo(level: 0, state: BatteryState.unknown)) {
    _init();
  }

  Future<void> _init() async {
    final level = await _battery.batteryLevel;
    final stateStr = await _battery.batteryState;
    state = BatteryStateInfo(level: level, state: stateStr);

    _subscription = _battery.onBatteryStateChanged
        .listen((BatteryState batteryState) async {
      final currentLevel = await _battery.batteryLevel;
      state = BatteryStateInfo(level: currentLevel, state: batteryState);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final batteryProvider =
    StateNotifierProvider<BatteryNotifier, BatteryStateInfo>((ref) {
  return BatteryNotifier();
});
