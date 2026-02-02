// lib/models/device.dart
class Device {
  final int id;
  final String deviceId;
  final String name;
  final bool isOwner;
  final DateTime addedAt;
  DeviceStatus? status;
  bool heatingEnabled; // Опалення увімкнено/вимкнено

  Device({
    required this.id,
    required this.deviceId,
    required this.name,
    required this.isOwner,
    required this.addedAt,
    this.status,
    this.heatingEnabled = true, // За замовчуванням увімкнено
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    return Device(
      id: json['id'],
      deviceId: json['device_id'],
      name: json['name'],
      isOwner: json['is_owner'] ?? false,
      addedAt: DateTime.parse(json['added_at']),
      status:
          json['status'] != null ? DeviceStatus.fromJson(json['status']) : null,
      heatingEnabled: json['heating_enabled'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'device_id': deviceId,
      'name': name,
      'is_owner': isOwner,
      'added_at': addedAt.toIso8601String(),
      'status': status?.toJson(),
      'heating_enabled': heatingEnabled,
    };
  }

  Device copyWith({
    DeviceStatus? status,
    bool? heatingEnabled,
  }) {
    return Device(
      id: id,
      deviceId: deviceId,
      name: name,
      isOwner: isOwner,
      addedAt: addedAt,
      status: status ?? this.status,
      heatingEnabled: heatingEnabled ?? this.heatingEnabled,
    );
  }
}

class DeviceStatus {
  final bool online;
  final int? wifiRSSI;
  final int? uptime;
  final int? freeHeap;
  final DateTime? lastSeen;
  final double? powerKw;
  final double? energyKwh;
  final DateTime? lastEnergyUpdate;

  DeviceStatus({
    required this.online,
    this.wifiRSSI,
    this.uptime,
    this.freeHeap,
    this.lastSeen,
    this.powerKw,
    this.energyKwh,
    this.lastEnergyUpdate,
  });

  factory DeviceStatus.fromJson(Map<String, dynamic> json) {
    return DeviceStatus(
      online: json['online'] ?? false,
      wifiRSSI: json['wifiRSSI'],
      uptime: json['uptime'],
      freeHeap: json['freeHeap'],
      lastSeen:
          json['lastSeen'] != null ? DateTime.parse(json['lastSeen']) : null,
      powerKw: json['powerKw']?.toDouble(),
      energyKwh: json['energyKwh']?.toDouble(),
      lastEnergyUpdate: json['lastEnergyUpdate'] != null
          ? DateTime.parse(json['lastEnergyUpdate'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'online': online,
      'wifiRSSI': wifiRSSI,
      'uptime': uptime,
      'freeHeap': freeHeap,
      'lastSeen': lastSeen?.toIso8601String(),
      'powerKw': powerKw,
      'energyKwh': energyKwh,
      'lastEnergyUpdate': lastEnergyUpdate?.toIso8601String(),
    };
  }

  DeviceStatus copyWith({
    bool? online,
    int? wifiRSSI,
    int? uptime,
    int? freeHeap,
    DateTime? lastSeen,
    double? powerKw,
    double? energyKwh,
    DateTime? lastEnergyUpdate,
  }) {
    return DeviceStatus(
      online: online ?? this.online,
      wifiRSSI: wifiRSSI ?? this.wifiRSSI,
      uptime: uptime ?? this.uptime,
      freeHeap: freeHeap ?? this.freeHeap,
      lastSeen: lastSeen ?? this.lastSeen,
      powerKw: powerKw ?? this.powerKw,
      energyKwh: energyKwh ?? this.energyKwh,
      lastEnergyUpdate: lastEnergyUpdate ?? this.lastEnergyUpdate,
    );
  }
}
