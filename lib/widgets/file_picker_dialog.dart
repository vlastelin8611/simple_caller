import 'package:flutter/material.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

class FilePickerDialog extends StatefulWidget {
  final Function(String filePath, String fileType) onFileSelected;
  
  const FilePickerDialog({
    super.key,
    required this.onFileSelected,
  });

  @override
  State<FilePickerDialog> createState() => _FilePickerDialogState();
}

class _FilePickerDialogState extends State<FilePickerDialog> {
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Share File',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 24),
            
            // File type options
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              children: [
                _buildFileTypeOption(
                  icon: Icons.photo_library,
                  label: 'Photos',
                  color: Colors.green,
                  onTap: () => _pickImage(context),
                ),
                _buildFileTypeOption(
                  icon: Icons.videocam,
                  label: 'Videos',
                  color: Colors.red,
                  onTap: () => _pickVideo(context),
                ),
                _buildFileTypeOption(
                  icon: Icons.insert_drive_file,
                  label: 'Documents',
                  color: Colors.blue,
                  onTap: () => _pickDocument(context),
                ),
                _buildFileTypeOption(
                  icon: Icons.audiotrack,
                  label: 'Audio',
                  color: Colors.orange,
                  onTap: () => _pickAudio(context),
                ),
                _buildFileTypeOption(
                  icon: Icons.location_on,
                  label: 'Location',
                  color: Colors.purple,
                  onTap: () => _shareLocation(context),
                ),
                _buildFileTypeOption(
                  icon: Icons.contact_page,
                  label: 'Contact',
                  color: Colors.teal,
                  onTap: () => _shareContact(context),
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFileTypeOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: color),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _pickImage(BuildContext context) async {
    Navigator.of(context).pop();
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 80,
      );
      
      if (image != null) {
        widget.onFileSelected(image.path, 'image');
      }
    } catch (e) {
      _showError(context, 'Failed to pick image: $e');
    }
  }

  void _pickVideo(BuildContext context) async {
    Navigator.of(context).pop();
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? video = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 10),
      );
      
      if (video != null) {
        widget.onFileSelected(video.path, 'video');
      }
    } catch (e) {
      _showError(context, 'Failed to pick video: $e');
    }
  }

  void _pickDocument(BuildContext context) async {
    Navigator.of(context).pop();
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'xlsx', 'ppt', 'pptx'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.path != null) {
          widget.onFileSelected(file.path!, 'document');
        }
      }
    } catch (e) {
      _showError(context, 'Failed to pick document: $e');
    }
  }

  void _pickAudio(BuildContext context) async {
    Navigator.of(context).pop();
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.path != null) {
          widget.onFileSelected(file.path!, 'audio');
        }
      }
    } catch (e) {
      _showError(context, 'Failed to pick audio: $e');
    }
  }

  void _shareLocation(BuildContext context) async {
    Navigator.of(context).pop();
    // For now, location sharing is disabled as it requires GPS permissions
    _showFeatureNotAvailable(context, 'Location sharing');
  }

  void _shareContact(BuildContext context) async {
    Navigator.of(context).pop();
    // For now, contact sharing is disabled - use QR codes or text codes instead
    _showFeatureNotAvailable(context, 'Contact sharing');
  }

  void _showError(BuildContext context, String error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }
  
  void _showFeatureNotAvailable(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature is coming soon'),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
