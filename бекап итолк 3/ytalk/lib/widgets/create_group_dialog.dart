import 'package:flutter/material.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/widgets/contact_list_dialog.dart';
import 'package:ytalk/widgets/user_avatar.dart';

class CreateGroupDialog extends StatefulWidget {
  final List<User> contacts;
  final String currentUserId;

  const CreateGroupDialog({
    super.key,
    required this.contacts,
    required this.currentUserId,
  });

  @override
  State<CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<CreateGroupDialog> {
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  List<User> _selectedParticipants = [];
  
  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _selectParticipants() async {
    final List<User>? selectedUsers = await showDialog<List<User>>(
      context: context,
      builder: (context) => ContactListDialog(
        contacts: widget.contacts,
        multiSelect: true,
        title: 'Add Participants',
        excludeIds: [widget.currentUserId], // Exclude current user
      ),
    );

    if (selectedUsers != null) {
      setState(() {
        _selectedParticipants = selectedUsers;
      });
    }
  }

  void _removeParticipant(User user) {
    setState(() {
      _selectedParticipants.removeWhere((p) => p.id == user.id);
    });
  }

  void _createGroup() {
    if (_formKey.currentState!.validate() && _selectedParticipants.isNotEmpty) {
      final result = {
        'name': _nameController.text.trim(),
        'participants': _selectedParticipants,
      };
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Create Group Chat',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),

            // Form content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Group name input
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Group Name',
                          hintText: 'Enter group name',
                          prefixIcon: Icon(Icons.group),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a group name';
                          }
                          if (value.trim().length < 2) {
                            return 'Group name must be at least 2 characters';
                          }
                          return null;
                        },
                        textInputAction: TextInputAction.next,
                      ),

                      const SizedBox(height: 24),

                      // Participants section
                      Row(
                        children: [
                          Text(
                            'Participants',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_selectedParticipants.length}',
                              style: TextStyle(
                                color: Theme.of(context).primaryColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _selectParticipants,
                            icon: const Icon(Icons.add),
                            label: const Text('Add'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Selected participants list
                      if (_selectedParticipants.isEmpty)
                        _buildEmptyParticipants()
                      else
                        _buildParticipantsList(),

                      const SizedBox(height: 24),

                      // Info card
                      Card(
                        color: Colors.blue.withOpacity(0.1),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Theme.of(context).primaryColor,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Group Chat Features',
                                      style: TextStyle(
                                        color: Theme.of(context).primaryColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '• Up to 50 participants\n• Video and voice calls\n• Screen sharing\n• Local network only',
                                      style: TextStyle(
                                        color: Theme.of(context).primaryColor,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Action buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _selectedParticipants.isEmpty ? null : _createGroup,
                    child: const Text('Create Group'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyParticipants() {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.group_add,
              size: 32,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 8),
            Text(
              'No participants added',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _selectParticipants,
              child: const Text('Add participants'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildParticipantsList() {
    return Container(
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListView.builder(
        shrinkWrap: true,
        itemCount: _selectedParticipants.length,
        itemBuilder: (context, index) {
          final participant = _selectedParticipants[index];
          return ListTile(
            leading: UserAvatar(
              name: participant.displayName,
              size: 40,
            ),
            title: Text(
              participant.displayName,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              participant.isOnline ? 'Online' : 'Offline',
              style: TextStyle(
                color: participant.isOnline ? Colors.green : Colors.grey[600],
                fontSize: 12,
              ),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.remove_circle, color: Colors.red),
              onPressed: () => _removeParticipant(participant),
              tooltip: 'Remove participant',
            ),
          );
        },
      ),
    );
  }
}
