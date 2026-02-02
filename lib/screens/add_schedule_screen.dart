// lib/screens/add_schedule_screen.dart
// СПРОЩЕНО: Тільки RANGE розклади, автоматичний протилежний режим

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/device.dart';
import '../models/energy_schedule.dart';
import '../providers/energy_provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

class AddScheduleScreen extends StatefulWidget {
  final Device device;
  final EnergySchedule? schedule;

  const AddScheduleScreen({
    super.key,
    required this.device,
    this.schedule,
  });

  @override
  State<AddScheduleScreen> createState() => _AddScheduleScreenState();
}

class _AddScheduleScreenState extends State<AddScheduleScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  TimeOfDay _startTime = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 20, minute: 0);
  String _targetMode = 'solar';
  ScheduleRepeatType _repeatType = ScheduleRepeatType.daily;
  Set<int> _selectedWeekDays = {};
  bool _isEnabled = true;
  bool _isLoading = false;
  bool _isCheckingLimit = true;

  List<Map<String, dynamic>> _conflicts = [];
  ScheduleLimitInfo? _limitInfo;

  bool get _isEditing => widget.schedule != null;

  // Автоматичний протилежний режим
  String get _secondaryMode => _targetMode == 'solar' ? 'grid' : 'solar';

  @override
  void initState() {
    super.initState();
    _loadLimitInfo();

    if (_isEditing) {
      final schedule = widget.schedule!;
      _nameController.text = schedule.name;
      _targetMode = schedule.targetMode;
      _repeatType = ScheduleRepeatType.fromString(schedule.repeatType);
      _selectedWeekDays = schedule.repeatDays?.toSet() ?? {};
      _isEnabled = schedule.isEnabled;
      _startTime = TimeOfDay(
        hour: schedule.startHour,
        minute: schedule.startMinute,
      );
      _endTime = TimeOfDay(
        hour: schedule.endHour,
        minute: schedule.endMinute,
      );
    }
  }

  Future<void> _loadLimitInfo() async {
    setState(() => _isCheckingLimit = true);

    final energyProvider = context.read<EnergyProvider>();
    final limitInfo =
        await energyProvider.loadScheduleLimit(widget.device.deviceId);

    if (mounted) {
      setState(() {
        _limitInfo = limitInfo;
        _isCheckingLimit = false;
      });

      if (limitInfo != null && !limitInfo.canCreate && !_isEditing) {
        _showLimitReachedAndClose();
      }
    }
  }

  void _showLimitReachedAndClose() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.block, color: Colors.red.shade700, size: 24),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Text('Ліміт досягнуто')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Максимум ${_limitInfo?.max ?? 3} розклади для одного пристрою.',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.lightbulb_outline,
                      color: Colors.orange.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Видаліть старі розклади для створення нових.',
                      style: TextStyle(
                          fontSize: 13, color: Colors.orange.shade700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3B82F6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Зрозуміло'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  EnergySchedule _buildScheduleObject() {
    final authProvider = context.read<AuthProvider>();

    int userId;
    if (authProvider.user!.id is int) {
      userId = authProvider.user!.id as int;
    } else {
      userId = int.parse(authProvider.user!.id.toString());
    }

    List<int>? repeatDaysList;
    if (_repeatType == ScheduleRepeatType.weekly) {
      repeatDaysList = _selectedWeekDays.toList()..sort();
    }

    return EnergySchedule(
      id: _isEditing ? widget.schedule!.id : null,
      deviceId: widget.device.deviceId,
      userId: userId,
      name: _nameController.text.trim(),
      targetMode: _targetMode,
      startHour: _startTime.hour,
      startMinute: _startTime.minute,
      endHour: _endTime.hour,
      endMinute: _endTime.minute,
      repeatType: _repeatType.value,
      repeatDays: repeatDaysList,
      isEnabled: _isEnabled,
    );
  }

  Future<void> _saveSchedule() async {
    if (!_formKey.currentState!.validate()) return;

    if (_repeatType == ScheduleRepeatType.weekly && _selectedWeekDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Виберіть хоча б один день тижня'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final energyProvider = context.read<EnergyProvider>();
    final schedule = _buildScheduleObject();

    try {
      bool success;
      if (_isEditing) {
        success = await energyProvider.updateSchedule(
          widget.device.deviceId,
          widget.schedule!.id!,
          schedule,
        );
      } else {
        success = await energyProvider.createSchedule(
          widget.device.deviceId,
          schedule,
        );
      }

      if (mounted) {
        setState(() => _isLoading = false);

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(_isEditing ? 'Розклад оновлено' : 'Розклад створено'),
                ],
              ),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context, true);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(energyProvider.error ?? 'Помилка збереження'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } on ScheduleLimitException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showLimitDialog(e);
      }
    } on ScheduleConflictException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _conflicts = e.conflicts;
        });
        _showConflictDialog();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Помилка: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showLimitDialog(ScheduleLimitException e) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.block, color: Colors.red.shade700),
            const SizedBox(width: 8),
            const Text('Ліміт досягнуто'),
          ],
        ),
        content: Text('${e.currentCount}/${e.maxCount} розкладів використано.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showConflictDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.warning_amber, color: Colors.orange.shade700),
            const SizedBox(width: 8),
            const Expanded(child: Text('Конфлікт розкладів')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Цей розклад конфліктує з існуючими:',
                style: TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              ..._conflicts.map((c) => _buildConflictItem(c)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        color: Colors.red.shade700, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Змініть час або видаліть конфліктні розклади.',
                        style:
                            TextStyle(fontSize: 12, color: Colors.red.shade700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() => _conflicts.clear());
            },
            child: const Text('Зрозуміло'),
          ),
        ],
      ),
    );
  }

  Widget _buildConflictItem(Map<String, dynamic> conflict) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule, size: 18, color: Colors.orange.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  conflict['existingName'] ?? 'Розклад',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.orange.shade700,
                  ),
                ),
                Text(
                  conflict['message'] ?? '',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingLimit) {
      return Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Редагування' : 'Новий розклад'),
          backgroundColor: const Color(0xFF3B82F6),
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Перевірка ліміту...'),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Редагування' : 'Новий розклад'),
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Ліміт Info
            if (!_isEditing && _limitInfo != null) _buildLimitCard(),

            // Конфлікти Warning
            if (_conflicts.isNotEmpty) _buildConflictsWarning(),

            // Назва
            _buildNameField(),
            const SizedBox(height: 24),

            // Режим в діапазоні
            _buildModeSelector(),
            const SizedBox(height: 24),

            // Діапазон часу
            _buildTimeRangeSelector(),
            const SizedBox(height: 24),

            // Повторення
            _buildRepeatSelector(),
            const SizedBox(height: 24),

            // Активний
            _buildEnabledSwitch(),
            const SizedBox(height: 32),

            // Кнопка збереження
            _buildSaveButton(),
            const SizedBox(height: 16),

            // Info Card
            _buildInfoCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildLimitCard() {
    final remaining = _limitInfo!.remaining;
    final color = remaining <= 1 ? Colors.orange : Colors.green;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.shade200),
      ),
      child: Row(
        children: [
          Icon(
            remaining <= 1 ? Icons.warning_amber : Icons.check_circle_outline,
            color: color.shade700,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Можна створити ще $remaining розклад(ів)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: color.shade700,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: color.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_limitInfo!.current}/${_limitInfo!.max}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConflictsWarning() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.warning, color: Colors.red.shade700),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Знайдено ${_conflicts.length} конфлікт(ів). Змініть час.',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.red.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNameField() {
    return TextFormField(
      controller: _nameController,
      decoration: InputDecoration(
        labelText: 'Назва розкладу',
        hintText: 'наприклад: Денний режим',
        prefixIcon: const Icon(Icons.edit),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.grey.shade50,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Введіть назву';
        }
        return null;
      },
    );
  }

  Widget _buildModeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Режим в діапазоні',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Text(
          'Поза діапазоном буде автоматично $_secondaryModeDisplay',
          style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _ModeCard(
                icon: Icons.wb_sunny,
                label: 'Сонячна',
                color: Colors.orange,
                isSelected: _targetMode == 'solar',
                onTap: () => setState(() => _targetMode = 'solar'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ModeCard(
                icon: Icons.location_city,
                label: 'Міська',
                color: Colors.blue,
                isSelected: _targetMode == 'grid',
                onTap: () => setState(() => _targetMode = 'grid'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String get _secondaryModeDisplay =>
      _secondaryMode == 'solar' ? 'Сонячна' : 'Міська';

  Widget _buildTimeRangeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Діапазон часу',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TimeSelector(
                time: _startTime,
                label: 'Початок',
                icon: Icons.play_arrow,
                onTap: () => _selectTime(isStart: true),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Icon(Icons.arrow_forward, color: Colors.grey.shade400),
            ),
            Expanded(
              child: _TimeSelector(
                time: _endTime,
                label: 'Кінець',
                icon: Icons.stop,
                onTap: () => _selectTime(isStart: false),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _selectTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(primary: Color(0xFF3B82F6)),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime = picked;
        }
        _conflicts.clear();
      });
    }
  }

  Widget _buildRepeatSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Повторення',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        ...ScheduleRepeatType.values
            .map((type) => RadioListTile<ScheduleRepeatType>(
                  value: type,
                  groupValue: _repeatType,
                  onChanged: (value) => setState(() {
                    _repeatType = value!;
                    if (_repeatType != ScheduleRepeatType.weekly) {
                      _selectedWeekDays.clear();
                    }
                    _conflicts.clear();
                  }),
                  title: Text(type.displayName),
                  activeColor: const Color(0xFF3B82F6),
                  contentPadding: EdgeInsets.zero,
                )),

        // Вибір днів тижня
        if (_repeatType == ScheduleRepeatType.weekly) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _WeekDayChip(
                  label: 'Пн',
                  day: 1,
                  isSelected: _selectedWeekDays.contains(1),
                  onTap: () => _toggleWeekDay(1)),
              _WeekDayChip(
                  label: 'Вт',
                  day: 2,
                  isSelected: _selectedWeekDays.contains(2),
                  onTap: () => _toggleWeekDay(2)),
              _WeekDayChip(
                  label: 'Ср',
                  day: 3,
                  isSelected: _selectedWeekDays.contains(3),
                  onTap: () => _toggleWeekDay(3)),
              _WeekDayChip(
                  label: 'Чт',
                  day: 4,
                  isSelected: _selectedWeekDays.contains(4),
                  onTap: () => _toggleWeekDay(4)),
              _WeekDayChip(
                  label: 'Пт',
                  day: 5,
                  isSelected: _selectedWeekDays.contains(5),
                  onTap: () => _toggleWeekDay(5)),
              _WeekDayChip(
                  label: 'Сб',
                  day: 6,
                  isSelected: _selectedWeekDays.contains(6),
                  onTap: () => _toggleWeekDay(6)),
              _WeekDayChip(
                  label: 'Нд',
                  day: 0,
                  isSelected: _selectedWeekDays.contains(0),
                  onTap: () => _toggleWeekDay(0)),
            ],
          ),
        ],
      ],
    );
  }

  void _toggleWeekDay(int day) {
    setState(() {
      if (_selectedWeekDays.contains(day)) {
        _selectedWeekDays.remove(day);
      } else {
        _selectedWeekDays.add(day);
      }
      _conflicts.clear();
    });
  }

  Widget _buildEnabledSwitch() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _isEnabled ? Colors.green.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isEnabled ? Colors.green.shade200 : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          Icon(
            _isEnabled ? Icons.check_circle : Icons.pause_circle,
            color: _isEnabled ? Colors.green : Colors.grey,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Активний розклад',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  _isEnabled ? 'Буде виконуватись автоматично' : 'Призупинено',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Switch(
            value: _isEnabled,
            onChanged: (v) => setState(() => _isEnabled = v),
            activeColor: Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return ElevatedButton(
      onPressed: _isLoading ? null : _saveSchedule,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF3B82F6),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      child: _isLoading
          ? const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                SizedBox(width: 12),
                Text('Збереження...', style: TextStyle(fontSize: 16)),
              ],
            )
          : Text(
              _isEditing ? 'Оновити розклад' : 'Створити розклад',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
    );
  }

  Widget _buildInfoCard() {
    final targetDisplay = _targetMode == 'solar' ? 'сонячна' : 'міська';
    final secondaryDisplay = _secondaryMode == 'solar' ? 'сонячна' : 'міська';

    return Card(
      color: Colors.blue.shade50,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Як це працює?',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '• ${_startTime.format(context)} - ${_endTime.format(context)}: $targetDisplay енергія\n'
              '• Інший час: $secondaryDisplay енергія (автоматично)\n'
              '• Працює офлайн на ESP32\n'
              '• Максимум ${_limitInfo?.max ?? 3} розклади на пристрій',
              style: TextStyle(
                  fontSize: 13, color: Colors.blue.shade700, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

// Допоміжні віджети
class _ModeCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.white,
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 36, color: isSelected ? color : Colors.grey),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? color : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeSelector extends StatelessWidget {
  final TimeOfDay time;
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _TimeSelector({
    required this.time,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: Colors.grey.shade700),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                  Text(
                    time.format(context),
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekDayChip extends StatelessWidget {
  final String label;
  final int day;
  final bool isSelected;
  final VoidCallback onTap;

  const _WeekDayChip({
    required this.label,
    required this.day,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3B82F6) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF3B82F6) : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade700,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}
