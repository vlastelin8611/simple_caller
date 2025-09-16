import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ytalk/widgets/file_picker_dialog.dart';

class ChatInput extends StatefulWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final Function(String) onTypingChanged;
  final Function(String path, String type)? onFileSelected;

  const ChatInput({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onTypingChanged,
    this.onFileSelected,
  });

  @override
  State<ChatInput> createState() => _ChatInputState();
}

class _ChatInputState extends State<ChatInput> {
  bool _canSend = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    final canSend = text.trim().isNotEmpty;
    
    if (_canSend != canSend) {
      setState(() => _canSend = canSend);
    }
    
    widget.onTypingChanged(text);
  }

  void _handleSend() {
    if (_canSend) {
      widget.onSend();
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Attach File',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildAttachmentOption(
                    icon: Icons.photo,
                    label: 'Photo',
                    onTap: () {
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        builder: (context) => FilePickerDialog(
                          onFileSelected: (path, type) => _handleFileAttachment(path, type),
                        ),
                      );
                    },
                  ),
                  _buildAttachmentOption(
                    icon: Icons.videocam,
                    label: 'Video',
                    onTap: () {
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        builder: (context) => FilePickerDialog(
                          onFileSelected: (path, type) => _handleFileAttachment(path, type),
                        ),
                      );
                    },
                  ),
                  _buildAttachmentOption(
                    icon: Icons.description,
                    label: 'File',
                    onTap: () {
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        builder: (context) => FilePickerDialog(
                          onFileSelected: (path, type) => _handleFileAttachment(path, type),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAttachmentOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: Theme.of(context).dividerColor,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Attachment button
              IconButton(
                onPressed: _showAttachmentOptions,
                icon: const Icon(Icons.attach_file),
                tooltip: 'Attach file',
                style: IconButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
              ),

              // Text input field
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 120),
                  child: RawKeyboardListener(
                    focusNode: FocusNode(),
                    onKey: (RawKeyEvent event) {
                      // Handle Enter key behavior
                      if (event.isKeyPressed(LogicalKeyboardKey.enter)) {
                        if (RawKeyboard.instance.keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
                            RawKeyboard.instance.keysPressed.contains(LogicalKeyboardKey.shiftRight)) {
                          // Shift+Enter: Allow new line (do nothing, default behavior)
                          return;
                        } else {
                          // Enter alone: Send message
                          if (_canSend) {
                            _handleSend();
                          }
                        }
                      }
                    },
                    child: TextField(
                      controller: widget.controller,
                      decoration: InputDecoration(
                        hintText: 'Type a message... (Enter to send, Shift+Enter for new line)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        isDense: true,
                      ),
                      maxLines: null,
                      textInputAction: TextInputAction.newline,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (value) => widget.onTypingChanged(value),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Send button
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                child: IconButton(
                  onPressed: _canSend ? _handleSend : null,
                  icon: Icon(
                    Icons.send,
                    color: _canSend 
                        ? Theme.of(context).colorScheme.primary 
                        : Theme.of(context).disabledColor,
                  ),
                  tooltip: 'Send message',
                  style: IconButton.styleFrom(
                    backgroundColor: _canSend 
                        ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleFileAttachment(String path, String type) {
    if (widget.onFileSelected != null) {
      widget.onFileSelected!(path, type);
    }
  }
}