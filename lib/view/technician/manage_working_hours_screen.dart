import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../viewmodel/technician_viewmodel.dart';

class ManageWorkingHoursScreen extends StatefulWidget {
  const ManageWorkingHoursScreen({super.key});

  @override
  State<ManageWorkingHoursScreen> createState() =>
      _ManageWorkingHoursScreenState();
}

class _ManageWorkingHoursScreenState extends State<ManageWorkingHoursScreen> {
  final List<String> _daysOfWeek = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday',
  ];

  Map<String, dynamic> _localSchedule = {};
  bool _isAvailable = false;
  bool _isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final viewModel = Provider.of<TechnicianViewModel>(
        context,
        listen: false,
      );
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        viewModel.loadWorkingHours(currentUser.uid).then((_) {
          if (mounted) {
            setState(() {
              _localSchedule = Map<String, dynamic>.from(
                viewModel.workingHours,
              );
              _isAvailable = viewModel.isAvailable;
              _isInitialized = true;
            });
          }
        });
      } else {
        _localSchedule = Map<String, dynamic>.from(viewModel.workingHours);
        _isAvailable = viewModel.isAvailable;
        _isInitialized = true;
      }
    }
  }

  String _capitalize(String s) =>
      s.isEmpty ? '' : '${s[0].toUpperCase()}${s.substring(1)}';

  Future<void> _selectTime(
    BuildContext context,
    String day,
    bool isStart,
  ) async {
    final dayData = Map<String, dynamic>.from(
      _localSchedule[day] ??
          {'enabled': true, 'start': '09:00', 'end': '17:00'},
    );
    final currentTimeStr = isStart ? dayData['start'] : dayData['end'];

    final parts = currentTimeStr.split(':');
    final initialHour = int.tryParse(parts[0]) ?? (isStart ? 9 : 17);
    final initialMinute = int.tryParse(parts[1]) ?? 0;

    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMinute),
    );

    if (picked != null) {
      final formattedTime =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';

      setState(() {
        if (isStart) {
          dayData['start'] = formattedTime;
        } else {
          dayData['end'] = formattedTime;
        }
        _localSchedule[day] = dayData;
      });
    }
  }

  bool _validateSchedule() {
    for (var day in _daysOfWeek) {
      final dayData = _localSchedule[day];
      if (dayData != null && dayData['enabled'] == true) {
        final start = dayData['start'].toString();
        final end = dayData['end'].toString();

        final startParts = start.split(':');
        final endParts = end.split(':');

        final startMinutes =
            (int.tryParse(startParts[0]) ?? 0) * 60 +
            (int.tryParse(startParts[1]) ?? 0);
        final endMinutes =
            (int.tryParse(endParts[0]) ?? 0) * 60 +
            (int.tryParse(endParts[1]) ?? 0);

        if (startMinutes >= endMinutes) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Invalid time range for ${_capitalize(day)}: Start time must be before end time.',
              ),
              backgroundColor: const Color(0xFFDC2626),
            ),
          );
          return false;
        }
      }
    }
    return true;
  }

  Future<void> _saveWorkingHours() async {
    if (!_validateSchedule()) return;

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User session expired. Please log in again.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    final viewModel = Provider.of<TechnicianViewModel>(context, listen: false);
    final success = await viewModel.saveWorkingHours(
      uid: currentUser.uid,
      hours: _localSchedule,
      availability: _isAvailable,
    );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Working hours successfully updated!'),
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            viewModel.errorMessage ?? 'Failed to update working hours.',
          ),
          backgroundColor: const Color(0xFFDC2626),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = Provider.of<TechnicianViewModel>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Manage working hours',
          style: TextStyle(
            color: Color(0xFF0F172A),
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: viewModel.isLoading && !_isInitialized
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF0066FF)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Instant Availability Card (Accepting Jobs Now)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _isAvailable
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.power_settings_new_rounded,
                            color: _isAvailable
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF64748B),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Accepting Jobs Right Now',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _isAvailable
                                    ? 'Online and receiving routine & emergency requests'
                                    : 'Offline / Paused from incoming dispatch',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _isAvailable
                                      ? const Color(0xFF16A34A)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isAvailable,
                          activeColor: const Color(0xFF16A34A),
                          onChanged: (val) {
                            setState(() {
                              _isAvailable = val;
                            });
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'WEEKLY SCHEDULE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF64748B),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Weekly Days Schedule List
                  ..._daysOfWeek.map((day) {
                    final dayData = Map<String, dynamic>.from(
                      _localSchedule[day] ??
                          {'enabled': true, 'start': '09:00', 'end': '17:00'},
                    );
                    final bool isEnabled = dayData['enabled'] == true;
                    final String startTime = dayData['start'] ?? '09:00';
                    final String endTime = dayData['end'] ?? '17:00';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isEnabled
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _capitalize(day),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isEnabled
                                      ? const Color(0xFF0F172A)
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                              Switch(
                                value: isEnabled,
                                activeColor: const Color(0xFF0066FF),
                                onChanged: (val) {
                                  setState(() {
                                    dayData['enabled'] = val;
                                    _localSchedule[day] = dayData;
                                  });
                                },
                              ),
                            ],
                          ),
                          if (isEnabled) ...[
                            const Divider(height: 16, color: Color(0xFFF1F5F9)),
                            Row(
                              children: [
                                const Text(
                                  'Hours:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      side: const BorderSide(
                                        color: Color(0xFFCBD5E1),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: () =>
                                        _selectTime(context, day, true),
                                    child: Text(
                                      startTime,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Text(
                                    'to',
                                    style: TextStyle(color: Color(0xFF64748B)),
                                  ),
                                ),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      side: const BorderSide(
                                        color: Color(0xFFCBD5E1),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    onPressed: () =>
                                        _selectTime(context, day, false),
                                    child: Text(
                                      endTime,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Day Off / Closed',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF94A3B8),
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 24),

                  // Save Changes Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0066FF),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      onPressed: viewModel.isSavingHours
                          ? null
                          : _saveWorkingHours,
                      child: viewModel.isSavingHours
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Save Working Hours',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }
}
