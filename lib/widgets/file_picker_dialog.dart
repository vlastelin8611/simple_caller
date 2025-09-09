import 'package:flutter/material.dart';
import 'dart:io';

class FilePickerDialog extends StatefulWidget {
  const FilePickerDialog({super.key});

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
    // For now, image sharing is disabled as it requires additional file handling
    _showFeatureNotAvailable(context, 'Image sharing');
  }

  void _pickVideo(BuildContext context) async {
    Navigator.of(context).pop();
    // For now, video sharing is disabled as it requires additional file handling
    _showFeatureNotAvailable(context, 'Video sharing');
  }

  void _pickDocument(BuildContext context) async {
    Navigator.of(context).pop();
    // For now, document sharing is disabled as it requires additional file handling
    _showFeatureNotAvailable(context, 'Document sharing');
  }

  void _pickAudio(BuildContext context) async {
    Navigator.of(context).pop();
    // For now, audio file sharing is disabled as it requires additional file handling
    _showFeatureNotAvailable(context, 'Audio sharing');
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

  void _showFeatureNotAvailable(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature is not available in this version'),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
