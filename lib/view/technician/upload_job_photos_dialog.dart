import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../model/booking_model.dart';
import '../../services/cloudinary_upload_service.dart';
import '../../services/fixio_api_client.dart';
import '../../viewmodel/booking_viewmodel.dart';

class UploadJobPhotosDialog extends StatefulWidget {
  final BookingModel booking;

  const UploadJobPhotosDialog({
    super.key,
    required this.booking,
  });

  static Future<bool?> show(BuildContext context, {required BookingModel booking}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => UploadJobPhotosDialog(booking: booking),
    );
  }

  @override
  State<UploadJobPhotosDialog> createState() => _UploadJobPhotosDialogState();
}

class _UploadJobPhotosDialogState extends State<UploadJobPhotosDialog> {
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selectedFiles = [];

  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String? _errorMessage;

  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
  static const int _maxFileSizeBytes = 8 * 1024 * 1024; // 8 MB

  Future<void> _pickImage(ImageSource source) async {
    setState(() => _errorMessage = null);
    try {
      if (_selectedFiles.length >= 5) {
        setState(() {
          _errorMessage = 'You can upload a maximum of 5 job photos.';
        });
        return;
      }

      final file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
      );

      if (file == null) return;

      final extension = file.name.split('.').last.toLowerCase();
      if (!_allowedExtensions.contains(extension)) {
        setState(() {
          _errorMessage =
              'Unsupported file format (${file.name}). Please select JPG, PNG, or WebP.';
        });
        return;
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > _maxFileSizeBytes) {
        setState(() {
          _errorMessage =
              '${file.name} exceeds maximum allowed size of 8 MB.';
        });
        return;
      }

      setState(() {
        _selectedFiles.add(file);
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Failed to select image: ${e.toString()}';
      });
    }
  }

  void _removeFile(int index) {
    setState(() {
      _selectedFiles.removeAt(index);
    });
  }

  Future<void> _handleCompleteJob({bool skipPhotos = false}) async {
    setState(() {
      _errorMessage = null;
    });

    List<String> uploadedUrls = [];

    if (!skipPhotos && _selectedFiles.isNotEmpty) {
      setState(() {
        _isUploading = true;
        _uploadProgress = 0.0;
      });

      try {
        final apiClient = Provider.of<FixioApiClient?>(context, listen: false);
        final uploader = CloudinaryUploadService(apiClient: apiClient);

        uploadedUrls = await uploader.uploadImages(
          _selectedFiles,
          onProgress: (p) {
            if (mounted) setState(() => _uploadProgress = p);
          },
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isUploading = false;
          _errorMessage = e.toString().replaceAll('Exception: ', '');
        });
        return;
      }
    }

    if (!mounted) return;
    setState(() => _isUploading = true);

    try {
      final bookingVm = context.read<BookingViewModel>();
      final isLegacyAssigned = widget.booking.status == 'assigned';
      final nextStatus = isLegacyAssigned ? 'accepted' : 'completed';

      final success = await bookingVm.updateAssignedBookingStatus(
        widget.booking.id,
        nextStatus,
        completionPhotos: uploadedUrls.isNotEmpty ? uploadedUrls : null,
      );

      if (!mounted) return;
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uploadedUrls.isNotEmpty
                  ? 'Completion submitted with ${uploadedUrls.length} photo(s) attached!'
                  : 'Completion submitted to customer.',
            ),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      } else {
        setState(() {
          _isUploading = false;
          _errorMessage = bookingVm.errorMessage ?? 'Failed to complete job.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _errorMessage = 'Failed to submit job completion: $e';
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Job Completion Photos',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _isUploading ? null : () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Warning Notice (Requirement #9)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFD97706), size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Only upload photos related to this job. Avoid sharing personal information.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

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

            // Camera / Gallery Source Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUploading
                        ? null
                        : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 20),
                    label: const Text('Camera'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      foregroundColor: const Color(0xFF0066FF),
                      side: const BorderSide(color: Color(0xFF0066FF)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUploading
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 20),
                    label: const Text('Gallery'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      foregroundColor: const Color(0xFF0066FF),
                      side: const BorderSide(color: Color(0xFF0066FF)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Selected Photos List Preview
            if (_selectedFiles.isNotEmpty) ...[
              Text(
                'Selected Photos (${_selectedFiles.length}/5):',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _selectedFiles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final file = _selectedFiles[index];
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.image_outlined,
                            color: Color(0xFF0066FF), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            file.name,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Color(0xFFDC2626), size: 20),
                          onPressed: _isUploading
                              ? null
                              : () => _removeFile(index),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],

            if (_isUploading) ...[
              LinearProgressIndicator(
                value: _uploadProgress > 0 ? _uploadProgress : null,
                backgroundColor: const Color(0xFFEFF6FF),
                color: const Color(0xFF0066FF),
              ),
              const SizedBox(height: 8),
              const Text(
                'Uploading job photos to secure cloud storage...',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
            ],

            // Submit / Skip Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isUploading
                        ? null
                        : () => _handleCompleteJob(skipPhotos: true),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('Skip Photos'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isUploading ? null : _handleCompleteJob,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _selectedFiles.isNotEmpty
                          ? 'Upload & Complete'
                          : 'Complete Job',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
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
