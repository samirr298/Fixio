import 'package:flutter/material.dart';

class ReceiveEmergencyUpdatesScreen extends StatefulWidget {
  const ReceiveEmergencyUpdatesScreen({super.key});

  @override
  State<ReceiveEmergencyUpdatesScreen> createState() =>
      _ReceiveEmergencyUpdatesScreenState();
}

class _ReceiveEmergencyUpdatesScreenState
    extends State<ReceiveEmergencyUpdatesScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _smsPhoneController = TextEditingController(text: '9841234567');
  final _secondaryNameController = TextEditingController(text: 'Suman Shrestha');
  final _secondaryPhoneController = TextEditingController(text: '9851098765');

  // State Variables
  final bool _isAuthorized = true; // AC1: Customer authorization
  bool _enablePushNotifications = true; // AC2: Push alerts
  bool _enableSmsAlerts = true; // AC2: SMS alerts
  bool _enableInAppSound = true; // AC2: Sound/vibration
  bool _enableSecondaryContact = false; // AC2: Secondary contact notification
  bool _overrideSilentMode = true; // Critical emergency alert override

  String _updateFrequency = 'Instant'; // 'Instant' or 'Milestones'
  String _selectedCountryCode = '+977';
  bool _isLoading = false;
  String? _errorMessage;
  String? _successMessage;

  // AC2: Simulated status timeline for active emergency request
  final String _activeDispatchId = 'FX-EMG-8842';
  final String _activeTechnicianName = 'Ramesh Thapa';
  final List<Map<String, dynamic>> _statusTimeline = [
    {
      'title': 'Emergency Dispatch Requested',
      'time': '10:42 AM',
      'status': 'Completed',
      'detail': 'Customer account #FX-9022 submitted burst pipe triage.',
    },
    {
      'title': 'Technician Assigned & Accepted',
      'time': '10:44 AM',
      'status': 'Completed',
      'detail': 'Pro Ramesh Thapa (4.9 ★) confirmed immediate dispatch.',
    },
    {
      'title': 'Technician En Route',
      'time': '10:47 AM (Now)',
      'status': 'In Progress',
      'detail': 'Pro is 2.1 km away. Estimated arrival in 12 mins.',
    },
    {
      'title': 'Arrived at Location',
      'time': 'Pending',
      'status': 'Pending',
      'detail': 'Technician will confirm arrival at 124 Durbar Marg.',
    },
    {
      'title': 'Emergency Issue Resolved',
      'time': 'Pending',
      'status': 'Pending',
      'detail': 'Final inspection, work summary, and safety sign-off.',
    },
  ];

  // AC4: Simulated notification feed history
  final List<Map<String, String>> _recentNotificationLogs = [
    {
      'time': '10:47 AM',
      'channel': 'Push & SMS',
      'text': 'Pro Ramesh Thapa is en route (ETA ~12 mins).',
    },
    {
      'time': '10:44 AM',
      'channel': 'Push Alert',
      'text': 'Dispatch #FX-EMG-8842 accepted by emergency plumber.',
    },
    {
      'time': '10:42 AM',
      'channel': 'System',
      'text': 'Emergency SOS request logged successfully.',
    },
  ];

  @override
  void dispose() {
    _smsPhoneController.dispose();
    _secondaryNameController.dispose();
    _secondaryPhoneController.dispose();
    super.dispose();
  }

  void _saveNotificationPreferences() async {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
    });

    // AC1: Authorization Validation
    if (!_isAuthorized) {
      setState(() {
        _errorMessage =
            'Unauthorized session. Please log in as an authorized customer to update emergency notification settings.';
      });
      return;
    }

    // AC3: Validation - At least one notification channel must be enabled
    if (!_enablePushNotifications && !_enableSmsAlerts) {
      setState(() {
        _errorMessage =
            'At least one update channel (Push Notifications or SMS Text) must remain enabled for emergency safety.';
      });
      return;
    }

    // AC3: Input Validation for Phone numbers
    if (!_formKey.currentState!.validate()) {
      setState(() {
        _errorMessage =
            'Please correct the phone number or contact fields marked in red.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    await Future.delayed(const Duration(milliseconds: 1200));

    if (!mounted) return;

    // AC4: Successful Record & Status Save Confirmation
    setState(() {
      _isLoading = false;
      _successMessage =
          'Emergency notification preferences saved! Real-time alerts for Dispatch #$_activeDispatchId are now active.';
      _recentNotificationLogs.insert(0, {
        'time': 'Just now',
        'channel': _enableSmsAlerts ? 'Push & SMS' : 'Push Only',
        'text':
            'Update preferences saved. Notification frequency: $_updateFrequency.',
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              'Receive Emergency Updates',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Real-Time Status Alerts',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Row(
              children: const [
                Icon(Icons.fiber_manual_record, color: Color(0xFF16A34A), size: 10),
                SizedBox(width: 4),
                Text(
                  'Live Feed Active',
                  style: TextStyle(
                    color: Color(0xFF16A34A),
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // AC1: Authorization & Active Emergency Banner
              _buildActiveDispatchBanner(),

              const SizedBox(height: 20),

              // AC5 / AC4 Message Feedback Banners
              if (_errorMessage != null) _buildErrorMessageBanner(),
              if (_successMessage != null) _buildSuccessMessageBanner(),

              // AC2: Real-time Request Status Timeline
              _buildSectionHeader(
                title: 'Live Request Status Progress',
                subtitle: 'Automatic status changes updated in real-time',
                icon: Icons.timeline_rounded,
              ),
              const SizedBox(height: 12),
              _buildStatusProgressTimeline(),

              const SizedBox(height: 24),

              // AC2 & AC3: Notification Channels Setup
              _buildSectionHeader(
                title: 'Notification Alert Channels',
                subtitle: 'Choose how you want to receive emergency changes',
                icon: Icons.notifications_active_outlined,
              ),
              const SizedBox(height: 12),
              _buildNotificationChannelsCard(),

              const SizedBox(height: 24),

              // AC2: Update Frequency & Critical Alert Overrides
              _buildSectionHeader(
                title: 'Alert Frequency & Overrides',
                subtitle: 'Customize frequency and sound behavior',
                icon: Icons.tune_rounded,
              ),
              const SizedBox(height: 12),
              _buildFrequencyAndOverrideCard(),

              const SizedBox(height: 24),

              // AC4: Notification Audit Log History
              _buildSectionHeader(
                title: 'Recent Update Notifications',
                subtitle: 'History of status alerts delivered to your device',
                icon: Icons.history_rounded,
              ),
              const SizedBox(height: 12),
              _buildNotificationHistoryLog(),

              const SizedBox(height: 24),

              // AC3 & AC4: Save Action Button
              SizedBox(
                height: 54,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _saveNotificationPreferences,
                  icon: _isLoading
                      ? const SizedBox.shrink()
                      : const Icon(Icons.check_circle_outline, size: 20),
                  label: _isLoading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Saving Alert Preferences...',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                      : const Text(
                          'Save Notification Preferences',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.2,
                          ),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0066FF),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    disabledBackgroundColor: const Color(0xFF93C5FD),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // Widget 1: Active Dispatch Banner (AC1)
  Widget _buildActiveDispatchBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626).withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bolt, color: Color(0xFFDC2626), size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Dispatch #$_activeDispatchId',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'PLUMBING',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0066FF),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Assigned Pro: $_activeTechnicianName • Customer Account #FX-9022',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Widget 2: Section Header Helper
  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF0066FF)),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ),
      ],
    );
  }

  // Widget 3: Real-time Status Progress Timeline (AC2)
  Widget _buildStatusProgressTimeline() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _statusTimeline.length,
        separatorBuilder: (context, index) => const Padding(
          padding: EdgeInsets.only(left: 15),
          child: SizedBox(
            height: 16,
            child: VerticalDivider(width: 2, color: Color(0xFFCBD5E1)),
          ),
        ),
        itemBuilder: (context, index) {
          final item = _statusTimeline[index];
          final isCompleted = item['status'] == 'Completed';
          final isInProgress = item['status'] == 'In Progress';

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Status Circle Indicator
              Container(
                margin: const EdgeInsets.only(top: 2),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? const Color(0xFF16A34A)
                      : isInProgress
                          ? const Color(0xFF0066FF)
                          : const Color(0xFFF1F5F9),
                  border: Border.all(
                    color: isCompleted
                        ? const Color(0xFF16A34A)
                        : isInProgress
                            ? const Color(0xFF0066FF)
                            : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Icon(
                  isCompleted
                      ? Icons.check
                      : isInProgress
                          ? Icons.navigation_outlined
                          : Icons.hourglass_empty_rounded,
                  color: isCompleted || isInProgress
                      ? Colors.white
                      : const Color(0xFF94A3B8),
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          item['title'],
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isInProgress
                                ? const Color(0xFF0066FF)
                                : const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          item['time'],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isInProgress
                                ? const Color(0xFF0066FF)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item['detail'],
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Widget 4: Notification Alert Channels (AC2 & AC3)
  Widget _buildNotificationChannelsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          // Push Notifications Switch
          SwitchListTile(
            value: _enablePushNotifications,
            activeThumbColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'App Push Notifications',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            subtitle: const Text(
              'Instant lock-screen updates on status changes',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            onChanged: (val) {
              setState(() => _enablePushNotifications = val);
            },
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // SMS Text Alert Switch & Phone Field
          SwitchListTile(
            value: _enableSmsAlerts,
            activeThumbColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'SMS Text Message Alerts',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            subtitle: const Text(
              'Receive SMS text messages when technician departs or arrives',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            onChanged: (val) {
              setState(() => _enableSmsAlerts = val);
            },
          ),
          if (_enableSmsAlerts) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  height: 46,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedCountryCode,
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedCountryCode = val);
                        }
                      },
                      items: ['+977', '+1', '+44', '+91']
                          .map((code) => DropdownMenuItem(
                                value: code,
                                child: Text(
                                  code,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _smsPhoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
                    decoration: InputDecoration(
                      hintText: 'Primary phone for SMS',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide:
                            const BorderSide(color: Color(0xFF0066FF), width: 1.5),
                      ),
                    ),
                    validator: (val) {
                      if (_enableSmsAlerts && (val == null || val.trim().length < 7)) {
                        return 'Enter a valid SMS phone number.';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],

          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // In-App Sound & Vibration Switch
          SwitchListTile(
            value: _enableInAppSound,
            activeThumbColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'High-Priority Alert Sound & Vibration',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            subtitle: const Text(
              'Play audible chime when technician updates status',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            onChanged: (val) {
              setState(() => _enableInAppSound = val);
            },
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),

          // Secondary Contact Alert Switch
          SwitchListTile(
            value: _enableSecondaryContact,
            activeThumbColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Notify Secondary Contact (Family/Landlord)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            subtitle: const Text(
              'Send parallel status updates to family or landlord',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            onChanged: (val) {
              setState(() => _enableSecondaryContact = val);
            },
          ),
          if (_enableSecondaryContact) ...[
            const SizedBox(height: 8),
            TextFormField(
              controller: _secondaryNameController,
              style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText: 'Secondary Contact Name (e.g. Suman Shrestha)',
                prefixIcon: const Icon(Icons.person_outline, size: 18),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      const BorderSide(color: Color(0xFF0066FF), width: 1.5),
                ),
              ),
              validator: (val) {
                if (_enableSecondaryContact && (val == null || val.trim().isEmpty)) {
                  return 'Enter secondary contact name.';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _secondaryPhoneController,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
              decoration: InputDecoration(
                hintText: 'Secondary Contact Phone Number',
                prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide:
                      const BorderSide(color: Color(0xFF0066FF), width: 1.5),
                ),
              ),
              validator: (val) {
                if (_enableSecondaryContact &&
                    (val == null || val.trim().length < 7)) {
                  return 'Enter valid secondary phone number.';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  // Widget 5: Update Frequency & Quiet Hours Override Card (AC2)
  Widget _buildFrequencyAndOverrideCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Notification Frequency',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          RadioListTile<String>(
            value: 'Instant',
            groupValue: _updateFrequency,
            activeColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Instant Updates (Every Status Change & Movement)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onChanged: (val) {
              if (val != null) setState(() => _updateFrequency = val);
            },
          ),
          RadioListTile<String>(
            value: 'Milestones',
            groupValue: _updateFrequency,
            activeColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Key Milestones Only (Departure & Arrival)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            onChanged: (val) {
              if (val != null) setState(() => _updateFrequency = val);
            },
          ),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _overrideSilentMode,
            activeColor: const Color(0xFF0066FF),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Override Silent Mode / Do Not Disturb',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            subtitle: const Text(
              'Ensures urgent technician arrival alerts chime even during night hours',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            onChanged: (val) {
              if (val != null) setState(() => _overrideSilentMode = val);
            },
          ),
        ],
      ),
    );
  }

  // Widget 6: Notification Audit Feed History (AC4)
  Widget _buildNotificationHistoryLog() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _recentNotificationLogs.length,
        separatorBuilder: (context, index) =>
            const Divider(height: 16, color: Color(0xFFF1F5F9)),
        itemBuilder: (context, index) {
          final log = _recentNotificationLogs[index];
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active,
                  color: Color(0xFF0066FF),
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          log['channel']!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0066FF),
                          ),
                        ),
                        Text(
                          log['time']!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      log['text']!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Error Banner Widget (AC5)
  Widget _buildErrorMessageBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(fontSize: 13, color: Color(0xFF991B1B)),
            ),
          ),
        ],
      ),
    );
  }

  // Success Banner Widget (AC4)
  Widget _buildSuccessMessageBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBF7D0)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_outline, color: Color(0xFF16A34A), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _successMessage!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF14532D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
