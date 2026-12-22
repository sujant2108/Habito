import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'util.dart';

final live = LiveHealth();

const int kStepGoal = 8000;

/// Real steps and heart rate:
///  - steps come live from the phone's step sensor (pedometer)
///  - a band's steps and heart rate come through Android Health Connect
///    (the band's own app writes into Health Connect, Habito reads it)
class LiveHealth extends ChangeNotifier {
  int phoneSteps = 0;
  int bandSteps = 0;
  int? heartRate;
  DateTime? heartAt;
  DateTime? lastSync;

  bool sensorRunning = false;
  bool sensorDenied = false;
  bool sensorMissing = false;

  bool bandConnected = false;
  bool bandBusy = false;
  String? bandMessage;

  StreamSubscription<StepCount>? _sub;
  Timer? _poll;
  DateTime _lastUpload = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastUploadSteps = -1;
  String? _uid;

  final _health = Health();
  final _types = [HealthDataType.STEPS, HealthDataType.HEART_RATE];
  final _perms = [HealthDataAccess.READ, HealthDataAccess.READ];

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  /// Today's steps: the larger of phone sensor and band, so nothing is double counted.
  int get steps => phoneSteps > bandSteps ? phoneSteps : bandSteps;
  String get source =>
      bandConnected && bandSteps >= phoneSteps && bandSteps > 0 ? 'Band via Health Connect' : 'Phone step sensor';

  // ------------------------------------------------------------ start / stop

  Future<void> start() async {
    if (!_android) return;
    _uid = myId;
    await _loadSaved();
    await _startSensor();
    // reconnect to Health Connect if it was connected before
    final wasOn = app.devices.any((d) => d['name'] == 'Health Connect' && d['connected'] == true);
    if (wasOn) {
      try {
        await _health.configure();
        final ok = await _health.hasPermissions(_types, permissions: _perms);
        if (ok == true) {
          bandConnected = true;
          _startPoll();
          await refreshBand();
        }
      } catch (_) {}
    }
    notifyListeners();
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _poll?.cancel();
    _poll = null;
    sensorRunning = false;
    _upload(force: true);
  }

  void reset() {
    stop();
    phoneSteps = 0;
    bandSteps = 0;
    heartRate = null;
    heartAt = null;
    lastSync = null;
    bandConnected = false;
    bandMessage = null;
    sensorDenied = false;
    sensorMissing = false;
    notifyListeners();
  }

  // ------------------------------------------------------------ phone sensor

  Future<void> _loadSaved() async {
    final p = await SharedPreferences.getInstance();
    final day = p.getString('st_day_$_uid');
    phoneSteps = day == ymd(DateTime.now()) ? (p.getInt('st_cnt_$_uid') ?? 0) : 0;
  }

  Future<void> retrySensor() async {
    sensorDenied = false;
    sensorMissing = false;
    await _startSensor();
  }

  Future<void> _startSensor() async {
    if (!_android || _sub != null) return;
    final st = await Permission.activityRecognition.request();
    if (!st.isGranted) {
      sensorDenied = true;
      notifyListeners();
      return;
    }
    sensorDenied = false;
    try {
      _sub = Pedometer.stepCountStream.listen(
        (e) => _onRaw(e.steps),
        onError: (_) {
          sensorMissing = true;
          sensorRunning = false;
          notifyListeners();
        },
        cancelOnError: false,
      );
      sensorRunning = true;
    } catch (_) {
      sensorMissing = true;
    }
    notifyListeners();
  }

  /// The sensor counts steps since the phone was switched on, so we keep the
  /// last reading and add only the difference. A new day starts again from 0.
  Future<void> _onRaw(int raw) async {
    final p = await SharedPreferences.getInstance();
    final today = ymd(DateTime.now());
    final uid = _uid ?? myId;
    final savedDay = p.getString('st_day_$uid');
    final lastRaw = p.getInt('st_raw_$uid');
    var count = p.getInt('st_cnt_$uid') ?? 0;
    if (savedDay != today) {
      count = 0;
    } else if (lastRaw != null) {
      count += raw >= lastRaw ? raw - lastRaw : raw; // raw < lastRaw = phone restarted
    }
    await p.setString('st_day_$uid', today);
    await p.setInt('st_raw_$uid', raw);
    await p.setInt('st_cnt_$uid', count);
    phoneSteps = count;
    notifyListeners();
    _upload();
  }

  // ------------------------------------------------------------ band (Health Connect)

  /// Asks for Health Connect access. Returns null on success, otherwise a message to show.
  Future<String?> connectBand() async {
    if (!_android) return 'Band connection works on Android phones.';
    bandBusy = true;
    bandMessage = null;
    notifyListeners();
    try {
      await _health.configure();
      final status = await _health.getHealthConnectSdkStatus();
      if (status != HealthConnectSdkStatus.sdkAvailable) {
        await _health.installHealthConnect();
        bandBusy = false;
        notifyListeners();
        return 'Install or update Health Connect from the Play Store, then tap Connect again.';
      }
      final ok = await _health.requestAuthorization(_types, permissions: _perms);
      if (!ok) {
        bandBusy = false;
        notifyListeners();
        return 'Permission was not given. Tap Connect and allow steps and heart rate.';
      }
      bandConnected = true;
      await app.setDevice('Health Connect', true);
      _startPoll();
      await refreshBand();
      bandBusy = false;
      notifyListeners();
      return null;
    } catch (e) {
      bandBusy = false;
      notifyListeners();
      return errText(e);
    }
  }

  Future<void> disconnectBand() async {
    _poll?.cancel();
    _poll = null;
    try {
      await _health.revokePermissions();
    } catch (_) {}
    bandConnected = false;
    bandSteps = 0;
    heartRate = null;
    heartAt = null;
    await app.setDevice('Health Connect', false);
    notifyListeners();
  }

  void _startPoll() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => refreshBand());
  }

  /// Reads today's steps and the latest heart rate from Health Connect.
  Future<void> refreshBand() async {
    if (!bandConnected) return;
    try {
      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day);
      final s = await _health.getTotalStepsInInterval(midnight, now);
      if (s != null) bandSteps = s;

      final pts = await _health.getHealthDataFromTypes(
        types: [HealthDataType.HEART_RATE],
        startTime: now.subtract(const Duration(hours: 24)),
        endTime: now,
      );
      HealthDataPoint? latest;
      for (final p in pts) {
        if (p.value is NumericHealthValue && (latest == null || p.dateTo.isAfter(latest.dateTo))) latest = p;
      }
      if (latest != null) {
        heartRate = (latest.value as NumericHealthValue).numericValue.round();
        heartAt = latest.dateTo;
      }
      lastSync = now;
      bandMessage = null;
    } catch (e) {
      bandMessage = errText(e);
    }
    notifyListeners();
    _upload();
  }

  // ------------------------------------------------------------ save to Supabase

  void _upload({bool force = false}) {
    if (sb.auth.currentUser == null) return;
    final n = DateTime.now();
    final s = steps;
    if (!force) {
      if (s == _lastUploadSteps) return;
      if (n.difference(_lastUpload).inSeconds < 45 && (s - _lastUploadSteps).abs() < 150) return;
    }
    if (s == 0 && heartRate == null) return;
    _lastUpload = n;
    _lastUploadSteps = s;
    app.setStat({'steps': s, if (heartRate != null) 'heart_rate': heartRate});
  }
}
