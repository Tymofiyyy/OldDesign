// lib/screens/energy_schedules_screen.dart
// СПРОЩЕНО: Тільки RANGE розклади

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/device.dart';
import '../models/energy_schedule.dart';
import '../providers/energy_provider.dart';
import '../services/api_service.dart';
import 'add_schedule_screen.dart';

class EnergySchedulesScreen extends StatefulWidget {
  final Device device;

  const EnergySchedulesScreen({super.key, required this.device});

  @override
  State<EnergySchedulesScreen> createState() => _EnergySchedulesScreenState();
}

class _EnergySchedulesScreenState extends State<EnergySchedulesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    final energyProvider = context.read<EnergyProvider>();
    await energyProvider.loadSchedules(widget.device.deviceId);
    await energyProvider.loadEnergyMode(widget.device.deviceId);
    await energyProvider.loadEnergyModeHistory(widget.device.deviceId);
    await energyProvider.loadScheduleLimit(widget.device.deviceId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Розклади • ${widget.device.name}'),
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: _showHistory,
            tooltip: 'Історія',
          ),
        ],
      ),
      body: Consumer<EnergyProvider>(
        builder: (context, energyProvider, _) {
          final schedules = energyProvider.getSchedules(widget.device.deviceId);
          final currentMode =
              energyProvider.getEnergyMode(widget.device.deviceId);
          final scheduleLimit =
              energyProvider.getScheduleLimit(widget.device.deviceId);

          return RefreshIndicator(
            onRefresh: _loadData,
            child: CustomScrollView(
              slivers: [
                // Поточний режим
                SliverToBoxAdapter(
                  child: _buildCurrentModeCard(currentMode),
                ),

                // Ліміт розкладів
                SliverToBoxAdapter(
                  child: _buildScheduleLimitCard(scheduleLimit),
                ),

                // Заголовок
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Автоматичні розклади',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${schedules.where((s) => s.isEnabled).length} активних',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Список або Empty State
                if (schedules.isEmpty)
                  SliverFillRemaining(child: _buildEmptyState(scheduleLimit))
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _ScheduleCard(
                          schedule: schedules[index],
                          onToggle: () => _toggleSchedule(schedules[index]),
                          onEdit: () => _editSchedule(schedules[index]),
                          onDelete: () => _deleteSchedule(schedules[index]),
                        ),
                        childCount: schedules.length,
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
          );
        },
      ),
      floatingActionButton: Consumer<EnergyProvider>(
        builder: (context, energyProvider, _) {
          final scheduleLimit =
              energyProvider.getScheduleLimit(widget.device.deviceId);
          final canCreate = scheduleLimit?.canCreate ?? true;

          return FloatingActionButton.extended(
            onPressed: canCreate ? _addSchedule : _showLimitDialog,
            icon: Icon(canCreate ? Icons.add : Icons.block),
            label: Text(canCreate ? 'Новий' : 'Ліміт'),
            backgroundColor: canCreate ? const Color(0xFF3B82F6) : Colors.grey,
            foregroundColor: Colors.white,
          );
        },
      ),
    );
  }

  Widget _buildCurrentModeCard(dynamic currentMode) {
    if (currentMode == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final isSolar = currentMode.isSolar;
    final color = isSolar ? Colors.orange : Colors.blue;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.shade50, Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.shade200, width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.shade100,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSolar ? Icons.wb_sunny : Icons.location_city,
              size: 32,
              color: color,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Поточний режим',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 4),
                Text(
                  isSolar ? 'Сонячна енергія' : 'Міська енергія',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      currentMode.changedBy == 'schedule'
                          ? Icons.schedule
                          : Icons.touch_app,
                      size: 14,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      currentMode.changedBy == 'schedule'
                          ? 'За розкладом'
                          : 'Вручну',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleLimitCard(ScheduleLimitInfo? limitInfo) {
    if (limitInfo == null) return const SizedBox.shrink();

    final progress = limitInfo.current / limitInfo.max;
    final color = limitInfo.limitReached
        ? Colors.red
        : limitInfo.remaining == 1
            ? Colors.orange
            : Colors.green;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.shade200),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                limitInfo.limitReached
                    ? Icons.warning
                    : Icons.check_circle_outline,
                color: color.shade700,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  limitInfo.limitReached
                      ? 'Ліміт досягнуто'
                      : 'Залишилось ${limitInfo.remaining}',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: color.shade700,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${limitInfo.current}/${limitInfo.max}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: color.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: color.shade100,
              valueColor: AlwaysStoppedAnimation(color),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ScheduleLimitInfo? limitInfo) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child:
                  Icon(Icons.schedule, size: 64, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 24),
            const Text(
              'Немає розкладів',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Створіть автоматичний розклад\nперемикання джерела енергії',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            if (limitInfo?.canCreate ?? true)
              ElevatedButton.icon(
                onPressed: _addSchedule,
                icon: const Icon(Icons.add),
                label: const Text('Створити розклад'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _addSchedule() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => AddScheduleScreen(device: widget.device)),
    );
    if (result == true && mounted) await _loadData();
  }

  void _editSchedule(EnergySchedule schedule) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) =>
              AddScheduleScreen(device: widget.device, schedule: schedule)),
    );
    if (result == true && mounted) await _loadData();
  }

  Future<void> _toggleSchedule(EnergySchedule schedule) async {
    final energyProvider = context.read<EnergyProvider>();
    final success = await energyProvider.toggleSchedule(
      widget.device.deviceId,
      schedule.id!,
      !schedule.isEnabled,
    );

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              schedule.isEnabled ? 'Розклад вимкнено' : 'Розклад увімкнено'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _deleteSchedule(EnergySchedule schedule) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Видалити розклад?'),
        content: Text('Видалити "${schedule.name}"?'),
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

    if (confirm == true && mounted) {
      final energyProvider = context.read<EnergyProvider>();
      final success = await energyProvider.deleteSchedule(
          widget.device.deviceId, schedule.id!);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? 'Розклад видалено' : 'Помилка'),
            backgroundColor: success ? Colors.green : Colors.red,
          ),
        );
      }
    }
  }

  void _showLimitDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning, color: Colors.orange.shade700),
            const SizedBox(width: 8),
            const Text('Ліміт досягнуто'),
          ],
        ),
        content: const Text('Видаліть старі розклади для створення нових.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showHistory() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _HistorySheet(device: widget.device),
    );
  }
}

// Картка розкладу
class _ScheduleCard extends StatelessWidget {
  final EnergySchedule schedule;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ScheduleCard({
    required this.schedule,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = schedule.isSolar ? Colors.orange : Colors.blue;
    final secondaryColor =
        schedule.secondaryMode == 'solar' ? Colors.orange : Colors.blue;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: schedule.isEnabled ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color:
              schedule.isEnabled ? primaryColor.shade200 : Colors.grey.shade300,
          width: schedule.isEnabled ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: schedule.isEnabled
                        ? primaryColor.shade50
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.date_range,
                    size: 24,
                    color: schedule.isEnabled ? primaryColor : Colors.grey,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        schedule.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color:
                              schedule.isEnabled ? Colors.black : Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        schedule.rangeString,
                        style: TextStyle(
                          fontSize: 14,
                          color:
                              schedule.isEnabled ? primaryColor : Colors.grey,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: schedule.isEnabled,
                  onChanged: (_) => onToggle(),
                  activeColor: primaryColor,
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Режими
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  // В діапазоні
                  Expanded(
                    child: _ModeChip(
                      label: 'В діапазоні',
                      mode: schedule.targetMode,
                      color: primaryColor,
                      isEnabled: schedule.isEnabled,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.swap_horiz,
                        size: 18, color: Colors.grey.shade400),
                  ),
                  // Поза діапазоном
                  Expanded(
                    child: _ModeChip(
                      label: 'Інший час',
                      mode: schedule.secondaryMode,
                      color: secondaryColor,
                      isEnabled: schedule.isEnabled,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Повторення
            Row(
              children: [
                Icon(Icons.repeat, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(
                  schedule.repeatTypeDisplay +
                      (schedule.repeatType == 'weekly' &&
                              schedule.weekDaysDisplay.isNotEmpty
                          ? ': ${schedule.weekDaysDisplay}'
                          : ''),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),

            const Divider(height: 24),

            // Дії
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit, size: 18),
                  label: const Text('Редагувати'),
                  style: TextButton.styleFrom(foregroundColor: Colors.blue),
                ),
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete, size: 18),
                  label: const Text('Видалити'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final String mode;
  final Color color;
  final bool isEnabled;

  const _ModeChip({
    required this.label,
    required this.mode,
    required this.color,
    required this.isEnabled,
  });

  @override
  Widget build(BuildContext context) {
    final isSolar = mode == 'solar';
    final effectiveColor = isEnabled ? color : Colors.grey;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: effectiveColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: effectiveColor.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style:
                TextStyle(fontSize: 10, color: effectiveColor.withOpacity(0.8)),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isSolar ? Icons.wb_sunny : Icons.location_city,
                size: 16,
                color: effectiveColor,
              ),
              const SizedBox(width: 4),
              Text(
                isSolar ? 'Сонце' : 'Місто',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: effectiveColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Історія
class _HistorySheet extends StatelessWidget {
  final Device device;

  const _HistorySheet({required this.device});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.history),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Історія перемикань',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Consumer<EnergyProvider>(
                builder: (context, energyProvider, _) {
                  final history = energyProvider.getHistory(device.deviceId);

                  if (history.isEmpty) {
                    return const Center(child: Text('Історія порожня'));
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: history.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (context, index) {
                      final record = history[index];

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: record.toMode == 'solar'
                              ? Colors.orange.shade100
                              : Colors.blue.shade100,
                          child: Icon(
                            record.toMode == 'solar'
                                ? Icons.wb_sunny
                                : Icons.location_city,
                            color: record.toMode == 'solar'
                                ? Colors.orange
                                : Colors.blue,
                          ),
                        ),
                        title: Text(record.displayText),
                        subtitle: Text(
                          DateFormat('dd.MM.yyyy HH:mm')
                              .format(record.timestamp),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
