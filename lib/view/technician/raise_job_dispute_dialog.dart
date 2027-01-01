import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../services/cloudinary_upload_service.dart';
import '../../services/fixio_api_client.dart';
import '../../viewmodel/booking_viewmodel.dart';

class RaiseJobDisputeDialog extends StatefulWidget {
  final BookingModel booking;
  final String technicianId;

  const RaiseJobDisputeDialog({
    super.key,
    required this.booking,
    required this.technicianId,
  });

  static Future<bool?> show(
    BuildContext context, {
    required BookingModel booking,
    required String technicianId,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RaiseJobDisputeDialog(
        booking: booking,
        technicianId: technicianId,
      ),
    );
  }

  @override
  State<RaiseJobDisputeDialog> createState() => _RaiseJobDisputeDialogState();
}

class _RaiseJobDisputeDialogState extends State<RaiseJobDisputeDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _evidencePhotos = [];

  String _selectedCategory = 'Payment Disagreement';
  bool _isSubmitting = false;
  String? _errorMessage;

  final List<String> _categories = [
    'Payment Disagreement',
    'Customer Unresponsive',
    'Property Damage False Claim',
    'Scope Creep / Extra Unpaid Work',
    'Safety Concern',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() => _errorMessage = null);
    try {
      if (_evidencePhotos.length >= 3) {
        setState(() {
          _errorMessage = 'You can attach up to 3 supporting photos.';
        });
        return;
      }
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (file != null) {
        setState(() {
          _evidencePhotos.add(file);
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to select image: $e';
      });
    }
  }

  void _submitDispute() async {
    setState(() => _errorMessage = null);

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final description = _descriptionController.text.trim();
    if (description.length < 10) {
      setState(() {
        _errorMessage = 'Please describe the issue in at least 10 characters.';
      });
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      List<String> uploadedPhotoUrls = [];
      if (_evidencePhotos.isNotEmpty) {
        final apiClient = Provider.of<FixioApiClient?>(context, listen: false);
        final uploader = CloudinaryUploadService(apiClient: apiClient);
        uploadedPhotoUrls = await uploader.uploadImages(_evidencePhotos);
      }

      final bookingVm = context.read<BookingViewModel>();
      final success = await bookingVm.raiseTechnicianJobDispute(
        bookingId: widget.booking.id,
        technicianId: widget.technicianId,
        category: _selectedCategory,
        description: description,
        photoUrls: uploadedPhotoUrls,
      );

      if (!mounted) return;

      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Dispute submitted! An admin reviewer has been notified.'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      } else {
        setState(() {
          _isSubmitting = false;
          _errorMessage = bookingVm.errorMessage ?? 'Failed to submit dispute.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: EdgeInsets.only(top: 80, bottom: bottomInset),
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Raise Job Dispute',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Booking Info Bar
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Booking Ref: ${widget.booking.id} • Customer: ${widget.booking.customerName}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF475569),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: Color(0xFFDC2626), size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Dispute Category Dropdown
              const Text(
                'Dispute Category *',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                items: _categories
                    .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedCategory = val);
                },
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Issue Description
              const Text(
                'Describe the Problem in Detail *',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                style: const TextStyle(fontSize: 14, color: Color(0xFF0F172A)),
                decoration: InputDecoration(
                  hintText:
                      'Explain what went wrong, disagreement details, or why this job requires admin review...',
                  hintStyle:
                      const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                validator: (val) {
                  if (val == null || val.trim().length < 10) {
                    return 'Describe the problem in at least 10 characters.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // Photo Evidence Attachments
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Attach Supporting Evidence:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF475569),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _pickPhoto,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                    label: const Text('Add Photo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0066FF),
                    ),
                  ),
                ],
              ),
              if (_evidencePhotos.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _evidencePhotos.map((file) {
                    return Chip(
                      label: Text(
                        file.name,
                        style: const TextStyle(fontSize: 11),
                      ),
                      deleteIcon: const Icon(Icons.cancel, size: 16),
                      onDeleted: () {
                        setState(() {
                          _evidencePhotos.remove(file);
                        });
                      },
                    );
                  }).toList(),
                ),
              ],

              const SizedBox(height: 16),

              // Security Notice (Requirement #8)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: const [
                    Icon(Icons.shield_outlined,
                        color: Color(0xFF64748B), size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Disputes are reviewed by authorized platform administrators. You cannot self-resolve an active dispute.',
                        style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Submit Button
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submitDispute,
                  icon: _isSubmitting
                      ? const SizedBox.shrink()
                      : const Icon(Icons.report_problem, size: 20),
                  label: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Submit Job Dispute',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
