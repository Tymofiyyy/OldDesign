// lib/screens/home_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../providers/auth_provider.dart';
import '../providers/device_provider.dart';
import '../providers/mqtt_provider.dart';
import '../widgets/device_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/energy_mode_toggle.dart';
import '../models/device.dart';
import 'add_device_screen.dart';
import 'device_detail_screen.dart';
import 'energy_schedules_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MqttProvider>().connect();
    });

    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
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
    final authProvider = context.watch<AuthProvider>();
    final deviceProvider = context.watch<DeviceProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context, authProvider),

            // Статистика
            _buildStats(deviceProvider),

            // Список пристроїв
            Expanded(
              child: RefreshIndicator(
                onRefresh: deviceProvider.fetchDevices,
                child: deviceProvider.isLoading &&
                        deviceProvider.devices.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : deviceProvider.devices.isEmpty
                        ? EmptyState(
                            onAddDevice: () => _navigateToAddDevice(context))
                        : _buildDeviceList(context, deviceProvider),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: deviceProvider.devices.isNotEmpty
          ? FloatingActionButton(
              onPressed: () => _navigateToAddDevice(context),
              backgroundColor: const Color(0xFF3B82F6),
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }

  Widget _buildHeader(BuildContext context, AuthProvider authProvider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.solar_power,
              color: Color(0xFFF59E0B),
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Solar Controller',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2937),
                  ),
                ),
                Text(
                  'Керування енергією',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),

          // User Avatar
          if (authProvider.user?.picture != null)
            CircleAvatar(
              radius: 18,
              backgroundImage: NetworkImage(authProvider.user!.picture!),
            )
          else
            CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFF3B82F6),
              child: Text(
                authProvider.user?.name[0] ?? 'U',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),

          IconButton(
            icon: const Icon(Icons.logout, color: Color(0xFF6B7280)),
            onPressed: () => _showLogoutDialog(context, authProvider),
          ),
        ],
      ),
    );
  }

  Widget _buildStats(DeviceProvider deviceProvider) {
    final onlineCount =
        deviceProvider.devices.where((d) => d.status?.online ?? false).length;
    final totalPower = deviceProvider.devices
        .where((d) => d.status?.online ?? false)
        .fold<double>(0, (sum, d) => sum + (d.status?.powerKw ?? 0));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: _StatCard(
              icon: Icons.devices,
              label: 'Пристроїв',
              value: deviceProvider.devices.length.toString(),
              color: const Color(0xFF3B82F6),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.wifi,
              label: 'Онлайн',
              value: onlineCount.toString(),
              color: const Color(0xFF10B981),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              icon: Icons.flash_on,
              label: 'Потужність',
              value: '${totalPower.toStringAsFixed(1)} kW',
              color: const Color(0xFFF59E0B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceList(BuildContext context, DeviceProvider deviceProvider) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: deviceProvider.devices.length,
      itemBuilder: (context, index) {
        final device = deviceProvider.devices[index];
        return Column(
          children: [
            // Energy Mode Toggle для кожного пристрою
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: EnergyModeToggle(
                device: device,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EnergySchedulesScreen(device: device),
                  ),
                ),
              ),
            ),
            // Device Card
            DeviceCard(
              device: device,
              onTap: () => _navigateToDeviceDetail(context, device),
              onDelete: () => _deleteDevice(context, device),
            ),
            if (index < deviceProvider.devices.length - 1)
              const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  void _navigateToAddDevice(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddDeviceScreen()),
    );
  }

  void _navigateToDeviceDetail(BuildContext context, Device device) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DeviceDetailScreen(device: device)),
    );
  }

  Future<void> _deleteDevice(BuildContext context, Device device) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Видалити пристрій?'),
        content: Text('Ви впевнені, що хочете видалити "${device.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Видалити'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      final success =
          await context.read<DeviceProvider>().deleteDevice(device.deviceId);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? 'Пристрій видалено' : 'Помилка видалення'),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showLogoutDialog(
      BuildContext context, AuthProvider authProvider) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Вихід'),
        content: const Text('Ви впевнені, що хочете вийти?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Скасувати'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Вийти'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await authProvider.logout();
    }
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            offset: const Offset(0, 2),
            blurRadius: 8,
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }
}
