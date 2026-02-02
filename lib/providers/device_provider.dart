// lib/providers/device_provider.dart
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/device.dart';
import '../services/api_service.dart';
import 'auth_provider.dart';
import 'mqtt_provider.dart';

class DeviceProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  AuthProvider? _authProvider;
  MqttProvider? _mqttProvider;

  List<Device> _devices = [];
  bool _isLoading = false;
  String? _error;

  // Кеш для heating стану (зберігається локально)
  final Map<String, bool> _heatingStates = {};

  List<Device> get devices => _devices;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void setMqttProvider(MqttProvider mqttProvider) {
    _mqttProvider = mqttProvider;
  }

  void updateAuth(AuthProvider authProvider) {
    _authProvider = authProvider;
    if (_authProvider?.isAuthenticated ?? false) {
      fetchDevices();
      _loadHeatingStates();
    }
  }

  // Завантаження heating станів з локального сховища
  Future<void> _loadHeatingStates() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (var device in _devices) {
        final key = 'heating_${device.deviceId}';
        final state = prefs.getBool(key) ?? true; // За замовчуванням увімкнено
        _heatingStates[device.deviceId] = state;
        device.heatingEnabled = state;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('DeviceProvider: Error loading heating states: $e');
    }
  }

  // Отримання heating стану для пристрою
  bool getHeatingState(String deviceId) {
    return _heatingStates[deviceId] ?? true;
  }

  // Перемикання heating стану
  Future<bool> toggleHeating(String deviceId) async {
    try {
      final currentState = _heatingStates[deviceId] ?? true;
      final newState = !currentState;

      // Оновлюємо локальний стан
      _heatingStates[deviceId] = newState;

      // Оновлюємо в моделі пристрою
      final index = _devices.indexWhere((d) => d.deviceId == deviceId);
      if (index != -1) {
        _devices[index].heatingEnabled = newState;
      }

      // Зберігаємо в локальне сховище
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('heating_$deviceId', newState);

      // Відправляємо команду на ESP32 через MQTT
      if (_mqttProvider != null) {
        await _mqttProvider!.publishCommand(deviceId, 'heating', newState);
      }

      debugPrint('DeviceProvider: Heating for $deviceId set to $newState');
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('DeviceProvider: Error toggling heating: $e');
      return false;
    }
  }

  // Встановлення конкретного heating стану
  Future<bool> setHeatingState(String deviceId, bool enabled) async {
    try {
      _heatingStates[deviceId] = enabled;

      final index = _devices.indexWhere((d) => d.deviceId == deviceId);
      if (index != -1) {
        _devices[index].heatingEnabled = enabled;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('heating_$deviceId', enabled);

      if (_mqttProvider != null) {
        await _mqttProvider!.publishCommand(deviceId, 'heating', enabled);
      }

      debugPrint('DeviceProvider: Heating for $deviceId set to $enabled');
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('DeviceProvider: Error setting heating: $e');
      return false;
    }
  }

  Future<void> fetchDevices() async {
    if (_authProvider?.token == null) {
      debugPrint('DeviceProvider: No token available for fetching devices');
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final data = await _apiService.getDevices(_authProvider!.token!);
      _devices = data.map<Device>((json) => Device.fromJson(json)).toList();

      // Завантажуємо heating стани після отримання пристроїв
      await _loadHeatingStates();

      debugPrint('DeviceProvider: Loaded ${_devices.length} devices');
    } catch (e) {
      _error = 'Помилка завантаження пристроїв';
      debugPrint('DeviceProvider: Error fetching devices: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> addDevice(
      String deviceId, String confirmationCode, String? name) async {
    if (_authProvider?.token == null) {
      debugPrint('DeviceProvider: No token available for adding device');
      return false;
    }

    try {
      final deviceData = await _apiService.addDevice(
        _authProvider!.token!,
        deviceId,
        confirmationCode,
        name,
      );

      if (deviceData != null) {
        final newDevice = Device.fromJson(deviceData);
        _devices.add(newDevice);

        // Встановлюємо heating за замовчуванням
        _heatingStates[deviceId] = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('heating_$deviceId', true);

        notifyListeners();
        debugPrint('DeviceProvider: Device $deviceId added successfully');
        return true;
      } else {
        debugPrint('DeviceProvider: Failed to add device - no data returned');
        return false;
      }
    } catch (e) {
      debugPrint('DeviceProvider: Error adding device: $e');
      return false;
    }
  }

  Future<bool> deleteDevice(String deviceId) async {
    if (_authProvider?.token == null) {
      debugPrint('DeviceProvider: No token available for deleting device');
      return false;
    }

    try {
      final success =
          await _apiService.deleteDevice(_authProvider!.token!, deviceId);

      if (success) {
        _devices.removeWhere((d) => d.deviceId == deviceId);
        _heatingStates.remove(deviceId);

        // Видаляємо з локального сховища
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('heating_$deviceId');

        notifyListeners();
        debugPrint('DeviceProvider: Device $deviceId deleted successfully');
        return true;
      } else {
        debugPrint('DeviceProvider: Failed to delete device $deviceId');
        return false;
      }
    } catch (e) {
      debugPrint('DeviceProvider: Error deleting device: $e');
      return false;
    }
  }

  Future<bool> shareDevice(String deviceId, String email) async {
    if (_authProvider?.token == null) {
      debugPrint('DeviceProvider: No token available for sharing device');
      return false;
    }

    try {
      final success =
          await _apiService.shareDevice(_authProvider!.token!, deviceId, email);

      if (success) {
        debugPrint(
            'DeviceProvider: Device $deviceId shared successfully with $email');
        return true;
      } else {
        debugPrint('DeviceProvider: Failed to share device $deviceId');
        return false;
      }
    } catch (e) {
      debugPrint('DeviceProvider: Error sharing device: $e');
      return false;
    }
  }

  void updateDeviceStatus(String deviceId, Map<String, dynamic> status) {
    final index = _devices.indexWhere((d) => d.deviceId == deviceId);
    if (index != -1) {
      final device = _devices[index];
      final currentStatus = device.status ?? DeviceStatus(online: false);

      final updatedStatus = DeviceStatus(
        online: status['online'] ?? currentStatus.online,
        wifiRSSI: status['wifiRSSI'] ?? currentStatus.wifiRSSI,
        uptime: status['uptime'] ?? currentStatus.uptime,
        freeHeap: status['freeHeap'] ?? currentStatus.freeHeap,
        lastSeen: DateTime.now(),
        powerKw: status['powerKw']?.toDouble() ?? currentStatus.powerKw,
        energyKwh: status['energyKwh']?.toDouble() ?? currentStatus.energyKwh,
        lastEnergyUpdate: status['lastEnergyUpdate'] != null
            ? DateTime.tryParse(status['lastEnergyUpdate']) ??
                currentStatus.lastEnergyUpdate
            : currentStatus.lastEnergyUpdate,
      );

      _devices[index] = device.copyWith(status: updatedStatus);
      notifyListeners();
    }
  }

  // Отримання пристрою за ID
  Device? getDevice(String deviceId) {
    try {
      return _devices.firstWhere((d) => d.deviceId == deviceId);
    } catch (e) {
      return null;
    }
  }
}
