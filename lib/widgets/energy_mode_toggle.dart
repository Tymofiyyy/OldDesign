// lib/widgets/energy_mode_toggle.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/device.dart';
import '../models/energy_mode.dart';
import '../providers/energy_provider.dart';

class EnergyModeToggle extends StatefulWidget {
  final Device device;
  final VoidCallback? onTap;

  const EnergyModeToggle({
    super.key,
    required this.device,
    this.onTap,
  });

  @override
  State<EnergyModeToggle> createState() => _EnergyModeToggleState();
}

class _EnergyModeToggleState extends State<EnergyModeToggle>
    with SingleTickerProviderStateMixin {
  bool _isChanging = false;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EnergyProvider>().loadEnergyMode(widget.device.deviceId);
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _toggleMode(EnergyMode currentMode) async {
    if (_isChanging) return;

    setState(() => _isChanging = true);
    _animationController.forward().then((_) => _animationController.reverse());

    final energyProvider = context.read<EnergyProvider>();
    final newMode = currentMode.isSolar ? 'grid' : 'solar';

    final success =
        await energyProvider.setEnergyMode(widget.device.deviceId, newMode);

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  newMode == 'solar' ? Icons.wb_sunny : Icons.location_city,
                  color: Colors.white,
                ),
                const SizedBox(width: 8),
                Text(newMode == 'solar' ? 'Сонячна енергія' : 'Міська енергія'),
              ],
            ),
            backgroundColor: newMode == 'solar' ? Colors.orange : Colors.blue,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Помилка перемикання'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
      setState(() => _isChanging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<EnergyProvider>(
      builder: (context, energyProvider, _) {
        final energyMode = energyProvider.getEnergyMode(widget.device.deviceId);

        if (energyMode == null) {
          return _buildLoadingState();
        }

        final isSolar = energyMode.isSolar;
        final primaryColor = isSolar ? Colors.orange : Colors.blue;

        return AnimatedBuilder(
          animation: _scaleAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      primaryColor.shade50,
                      Colors.white,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primaryColor.shade200, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withOpacity(0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _isChanging ? null : () => _toggleMode(energyMode),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          // Іконка режиму
                          _buildModeIcon(isSolar, primaryColor),
                          const SizedBox(width: 16),

                          // Інформація
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      widget.device.name,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const Spacer(),
                                    _buildSourceBadge(energyMode.changedBy),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  isSolar
                                      ? 'Сонячна енергія'
                                      : 'Міська енергія',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 12),

                          // Кнопки
                          Column(
                            children: [
                              // Перемикач
                              _buildToggleButton(isSolar, primaryColor),
                              if (widget.onTap != null) ...[
                                const SizedBox(height: 8),
                                _buildScheduleButton(),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.device.name,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const Text('Завантаження...'),
              ],
            ),
          ),
          if (widget.onTap != null)
            IconButton(
              icon: const Icon(Icons.schedule),
              onPressed: widget.onTap,
              color: Colors.grey,
            ),
        ],
      ),
    );
  }

  Widget _buildModeIcon(bool isSolar, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        shape: BoxShape.circle,
      ),
      child: Icon(
        isSolar ? Icons.wb_sunny : Icons.location_city,
        size: 28,
        color: color,
      ),
    );
  }

  Widget _buildSourceBadge(String changedBy) {
    final isSchedule = changedBy == 'schedule' || changedBy == 'schedule_range';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isSchedule ? Colors.purple.shade50 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSchedule ? Icons.schedule : Icons.touch_app,
            size: 12,
            color: isSchedule ? Colors.purple : Colors.grey.shade600,
          ),
          const SizedBox(width: 4),
          Text(
            isSchedule ? 'Авто' : 'Вручну',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isSchedule ? Colors.purple : Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleButton(bool isSolar, Color currentColor) {
    final oppositeColor = isSolar ? Colors.blue : Colors.orange;
    final oppositeIcon = isSolar ? Icons.location_city : Icons.wb_sunny;

    return GestureDetector(
      onTap: _isChanging
          ? null
          : () {
              final energyMode = context
                  .read<EnergyProvider>()
                  .getEnergyMode(widget.device.deviceId);
              if (energyMode != null) {
                _toggleMode(energyMode);
              }
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: _isChanging ? Colors.grey.shade200 : oppositeColor.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _isChanging ? Colors.grey.shade300 : oppositeColor.shade200,
          ),
        ),
        child: _isChanging
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(oppositeIcon, size: 16, color: oppositeColor),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward, size: 14, color: oppositeColor),
                ],
              ),
      ),
    );
  }

  Widget _buildScheduleButton() {
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule, size: 14, color: Colors.grey.shade700),
            const SizedBox(width: 4),
            Text(
              'Розклади',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
