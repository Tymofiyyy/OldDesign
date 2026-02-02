// lib/screens/device_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'dart:async';
import '../models/device.dart';
import '../providers/device_provider.dart';
import '../providers/auth_provider.dart';
import '../config/app_config.dart';
import 'energy_chart_screen.dart';

class DeviceDetailScreen extends StatefulWidget {
  final Device device;

  const DeviceDetailScreen({super.key, required this.device});

  @override
  State<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends State<DeviceDetailScreen> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) {
        context.read<DeviceProvider>().fetchDevices();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.device.name),
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (widget.device.isOwner)
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: () => _showShareDialog(context),
              tooltip: 'Поділитися',
            ),
        ],
      ),
      body: Consumer<DeviceProvider>(
        builder: (context, deviceProvider, _) {
          final currentDevice = deviceProvider.devices.firstWhere(
            (d) => d.deviceId == widget.device.deviceId,
            orElse: () => widget.device,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Status Card
                _buildStatusCard(currentDevice),
                const SizedBox(height: 16),

                // Heating Control Card
                _buildHeatingCard(context, deviceProvider, currentDevice),
                const SizedBox(height: 16),

                // Energy Card
                if (currentDevice.status?.online ?? false)
                  _buildEnergyCard(currentDevice),
                if (currentDevice.status?.online ?? false)
                  const SizedBox(height: 16),

                // Info Card
                _buildInfoCard(currentDevice),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusCard(Device device) {
    final isOnline = device.status?.online ?? false;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isOnline ? Colors.green.shade50 : Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.solar_power,
                size: 56,
                color: isOnline ? Colors.green : Colors.grey,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isOnline ? Colors.green : Colors.red,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isOnline ? 'Контролер онлайн' : 'Контролер офлайн',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isOnline ? Colors.green.shade700 : Colors.grey,
                  ),
                ),
              ],
            ),
            if (isOnline) ...[
              const SizedBox(height: 8),
              Text(
                'Працює в нормальному режимі',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeatingCard(
      BuildContext context, DeviceProvider deviceProvider, Device device) {
    final isHeatingOn = deviceProvider.getHeatingState(device.deviceId);
    final isOnline = device.status?.online ?? false;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color:
              isHeatingOn ? Colors.deepOrange.shade200 : Colors.grey.shade300,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isHeatingOn
                        ? Colors.deepOrange.shade50
                        : Colors.grey.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isHeatingOn ? Icons.local_fire_department : Icons.ac_unit,
                    size: 32,
                    color: isHeatingOn ? Colors.deepOrange : Colors.grey,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Опалення',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isHeatingOn ? 'Увімкнено' : 'Вимкнено',
                        style: TextStyle(
                          fontSize: 14,
                          color: isHeatingOn ? Colors.deepOrange : Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: isHeatingOn,
                  onChanged: isOnline
                      ? (_) async {
                          final success = await deviceProvider
                              .toggleHeating(device.deviceId);
                          if (mounted && success) {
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
                                    Text(newState
                                        ? 'Опалення увімкнено'
                                        : 'Опалення вимкнено'),
                                  ],
                                ),
                                backgroundColor:
                                    newState ? Colors.deepOrange : Colors.blue,
                              ),
                            );
                          }
                        }
                      : null,
                  activeColor: Colors.deepOrange,
                ),
              ],
            ),
            if (!isOnline) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 16, color: Colors.orange.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Контролер офлайн. Керування недоступне.',
                        style: TextStyle(
                            fontSize: 12, color: Colors.orange.shade700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEnergyCard(Device device) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Енергія',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                IconButton(
                  icon: const Icon(Icons.bar_chart, color: Color(0xFF3B82F6)),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => EnergyChartScreen(device: device)),
                  ),
                  tooltip: 'Графіки',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _EnergyMetric(
                    icon: Icons.flash_on,
                    value:
                        '${device.status?.powerKw?.toStringAsFixed(2) ?? "0.00"}',
                    unit: 'kW',
                    label: 'Потужність',
                    color: Colors.orange,
                  ),
                ),
                Container(
                  width: 1,
                  height: 70,
                  color: Colors.grey.shade200,
                ),
                Expanded(
                  child: _EnergyMetric(
                    icon: Icons.battery_charging_full,
                    value:
                        '${device.status?.energyKwh?.toStringAsFixed(2) ?? "0.00"}',
                    unit: 'kWh',
                    label: 'Енергія за день',
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => EnergyChartScreen(device: device)),
                ),
                icon: const Icon(Icons.show_chart),
                label: const Text('Переглянути графіки'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(Device device) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Інформація',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            _InfoRow(
              label: 'ID пристрою',
              value: device.deviceId,
              isMonospace: true,
            ),
            _InfoRow(
              label: 'Назва',
              value: device.name,
            ),
            _InfoRow(
              label: 'Статус',
              value: device.status?.online ?? false ? 'Онлайн' : 'Офлайн',
              valueColor:
                  device.status?.online ?? false ? Colors.green : Colors.red,
            ),
            if (device.status?.online ?? false) ...[
              _InfoRow(
                label: 'WiFi сигнал',
                value: '${device.status?.wifiRSSI ?? 0} dBm',
              ),
              _InfoRow(
                label: 'Час роботи',
                value: _formatUptime(device.status?.uptime ?? 0),
              ),
              _InfoRow(
                label: 'Вільна пам\'ять',
                value: _formatMemory(device.status?.freeHeap ?? 0),
              ),
            ],
            _InfoRow(
              label: 'Додано',
              value: _formatDate(device.addedAt),
            ),
          ],
        ),
      ),
    );
  }

  void _showShareDialog(BuildContext context) {
    final emailController = TextEditingController();
    List<Map<String, dynamic>> registeredUsers = [];
    bool isLoading = true;

    Future<void> loadUsers() async {
      try {
        final token = context.read<AuthProvider>().token;
        final response = await Dio().get(
          '${AppConfig.apiUrl}/users',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
        registeredUsers = List<Map<String, dynamic>>.from(response.data);
      } catch (e) {
        debugPrint('Error loading users: $e');
      }
    }

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          if (isLoading) {
            loadUsers().then((_) => setState(() => isLoading = false));
          }

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Поділитися пристроєм'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  )
                else if (registeredUsers.isNotEmpty) ...[
                  Container(
                    height: 150,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: registeredUsers.length,
                      itemBuilder: (context, index) {
                        final user = registeredUsers[index];
                        return ListTile(
                          title: Text(user['name'] ?? user['email']),
                          subtitle: Text(user['email']),
                          onTap: () {
                            emailController.text = user['email'];
                            setState(() {});
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: emailController,
                  decoration: InputDecoration(
                    labelText: 'Email користувача',
                    hintText: 'user@example.com',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Скасувати'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final email = emailController.text.trim();
                  if (email.isNotEmpty) {
                    Navigator.pop(context);
                    final success =
                        await context.read<DeviceProvider>().shareDevice(
                              widget.device.deviceId,
                              email,
                            );

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(success ? 'Доступ надано' : 'Помилка'),
                          backgroundColor: success ? Colors.green : Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Поділитися'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatUptime(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 24) {
      final days = hours ~/ 24;
      return '$daysд ${hours % 24}г';
    }
    return '${hours}г ${minutes}хв';
  }

  String _formatMemory(int bytes) {
    final kb = bytes / 1024;
    return '${kb.toStringAsFixed(1)} KB';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }
}

class _EnergyMetric extends StatelessWidget {
  final IconData icon;
  final String value;
  final String unit;
  final String label;
  final Color color;

  const _EnergyMetric({
    required this.icon,
    required this.value,
    required this.unit,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: TextStyle(
                  fontSize: 14,
                  color: color.withOpacity(0.7),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool isMonospace;

  const _InfoRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.isMonospace = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
          ),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: valueColor ?? Colors.black87,
                fontSize: 14,
                fontFamily: isMonospace ? 'monospace' : null,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
