// lib/widgets/device_card.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/device.dart';
import '../providers/device_provider.dart';

class DeviceCard extends StatelessWidget {
  final Device device;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const DeviceCard({
    super.key,
    required this.device,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isOnline = device.status?.online ?? false;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Іконка пристрою
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isOnline
                          ? Colors.green.shade50
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.solar_power,
                      size: 28,
                      color: isOnline ? Colors.green : Colors.grey,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          device.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isOnline ? Colors.green : Colors.red,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              isOnline ? 'Онлайн' : 'Офлайн',
                              style: TextStyle(
                                fontSize: 12,
                                color: isOnline ? Colors.green : Colors.red,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Heating Toggle
                  _HeatingToggle(device: device),
                ],
              ),

              const SizedBox(height: 12),

              // Device ID та власник
              Row(
                children: [
                  Expanded(
                    child: Text(
                      device.deviceId,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  if (device.isOwner)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDDEAFE),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Власник',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFF3B82F6),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: Colors.grey[500]),
                    onPressed: onDelete,
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),

              // Метрики пристрою
              if (isOnline && device.status != null) ...[
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _MetricItem(
                      icon: Icons.signal_wifi_4_bar,
                      value: '${device.status!.wifiRSSI ?? 0} dBm',
                      label: 'WiFi',
                    ),
                    _MetricItem(
                      icon: Icons.timer_outlined,
                      value: _formatUptime(device.status!.uptime ?? 0),
                      label: 'Час роботи',
                    ),
                    if (device.status!.powerKw != null)
                      _MetricItem(
                        icon: Icons.flash_on,
                        value:
                            '${device.status!.powerKw!.toStringAsFixed(2)} kW',
                        label: 'Потужність',
                        color: Colors.orange,
                      ),
                    if (device.status!.energyKwh != null)
                      _MetricItem(
                        icon: Icons.battery_charging_full,
                        value:
                            '${device.status!.energyKwh!.toStringAsFixed(1)} kWh',
                        label: 'Енергія',
                        color: Colors.green,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatUptime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 24) {
      final days = hours ~/ 24;
      return '${days}д ${hours % 24}г';
    }
    return '${hours}г ${minutes}хв';
  }
}

// Окремий віджет для Heating Toggle
class _HeatingToggle extends StatelessWidget {
  final Device device;

  const _HeatingToggle({required this.device});

  @override
  Widget build(BuildContext context) {
    return Consumer<DeviceProvider>(
      builder: (context, deviceProvider, _) {
        final isHeatingOn = deviceProvider.getHeatingState(device.deviceId);
        final isOnline = device.status?.online ?? false;

        return GestureDetector(
          onTap: isOnline
              ? () async {
                  final success =
                      await deviceProvider.toggleHeating(device.deviceId);
                  if (success && context.mounted) {
                    final newState =
                        deviceProvider.getHeatingState(device.deviceId);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            Icon(
                              newState
                                  ? Icons.local_fire_department
                                  : Icons.ac_unit,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              newState
                                  ? 'Опалення увімкнено'
                                  : 'Опалення вимкнено',
                            ),
                          ],
                        ),
                        backgroundColor:
                            newState ? Colors.deepOrange : Colors.blue,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                }
              : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isHeatingOn
                  ? Colors.deepOrange.shade50
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isHeatingOn
                    ? Colors.deepOrange.shade200
                    : Colors.grey.shade300,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isHeatingOn ? Icons.local_fire_department : Icons.ac_unit,
                  size: 20,
                  color: isHeatingOn ? Colors.deepOrange : Colors.grey,
                ),
                const SizedBox(width: 6),
                Text(
                  isHeatingOn ? 'ON' : 'OFF',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isHeatingOn ? Colors.deepOrange : Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MetricItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color? color;

  const _MetricItem({
    required this.icon,
    required this.value,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Colors.grey[600];

    return Column(
      children: [
        Icon(icon, size: 18, color: effectiveColor),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: effectiveColor,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.grey[500],
          ),
        ),
      ],
    );
  }
}
