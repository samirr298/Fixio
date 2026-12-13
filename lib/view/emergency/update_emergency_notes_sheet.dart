import 'package:flutter/material.dart';

import '../../model/emergency_progress_model.dart';

class UpdateEmergencyNotesSheet extends StatefulWidget {
  final EmergencyProgressModel request;
  final Function(EmergencyProgressModel updatedRequest) onNotesUpdated;

  const UpdateEmergencyNotesSheet({
    super.key,
    required this.request,
    required this.onNotesUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    required EmergencyProgressModel request,
    required Function(EmergencyProgressModel) onNotesUpdated,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => UpdateEmergencyNotesSheet(
        request: request,
        onNotesUpdated: onNotesUpdated,
      ),
    );
  }

  @override
  State<UpdateEmergencyNotesSheet> createState() =>
      _UpdateEmergencyNotesSheetState();
}

class _UpdateEmergencyNotesSheetState
    extends State<UpdateEmergencyNotesSheet> {
  late TextEditingController _notesController;
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.request.accessNotes);
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _saveNotes() {
    setState(() {
      _errorMessage = null;
    });

    final newNotes = _notesController.text.trim();

    // Validation (Acceptance Criteria 3)
    if (newNotes.isEmpty) {
      setState(() {
        _errorMessage = 'Access instructions cannot be empty. Please enter valve/gate details.';
      });
      return;
    }

    if (newNotes.length < 5) {
      setState(() {
        _errorMessage = 'Instructions too short. Please provide clear details for emergency pro.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
    });

    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });

      // Save Record Update (Acceptance Criteria 4)
      final updated = widget.request.copyWith(
        accessNotes: newNotes,
        lastUpdated: DateTime.now(),
      );

      widget.onNotesUpdated(updated);
      Navigator.pop(context); // Close sheet

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Emergency access instructions updated successfully!'),
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            const Row(
              children: [
                Icon(Icons.edit_note_rounded, color: Color(0xFF0066FF), size: 24),
                SizedBox(width: 10),
                Text(
                  'Update Access Instructions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Help specialist ${widget.request.specialistName} enter your building quickly.',
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: _notesController,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'e.g., Main water valve location, floor 4 elevator code, gate phone...',
                hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5),
                ),
              ),
            ),

            // Inline Validation Error (Acceptance Criteria 3)
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: const BorderSide(color: Color(0xFFCBD5E1)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel', style: TextStyle(color: Color(0xFF475569), fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0066FF),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    onPressed: _isSaving ? null : _saveNotes,
                    child: _isSaving
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Text(
                            'Save Notes',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
