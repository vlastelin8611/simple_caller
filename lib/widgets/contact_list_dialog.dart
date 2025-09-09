import 'package:flutter/material.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/widgets/user_avatar.dart';

class ContactListDialog extends StatefulWidget {
  final List<User> contacts;
  final bool multiSelect;
  final String? title;
  final List<String>? excludeIds;

  const ContactListDialog({
    super.key,
    required this.contacts,
    this.multiSelect = false,
    this.title,
    this.excludeIds,
  });

  @override
  State<ContactListDialog> createState() => _ContactListDialogState();
}

class _ContactListDialogState extends State<ContactListDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<User> _filteredContacts = [];
  Set<String> _selectedIds = <String>{};

  @override
  void initState() {
    super.initState();
    _filteredContacts = _getFilteredContacts();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<User> _getFilteredContacts() {
    List<User> contacts = widget.contacts;
    
    // Exclude specified IDs
    if (widget.excludeIds != null) {
      contacts = contacts.where((user) => !widget.excludeIds!.contains(user.id)).toList();
    }
    
    // Apply search filter
    final searchQuery = _searchController.text.toLowerCase();
    if (searchQuery.isNotEmpty) {
      contacts = contacts.where((user) => 
        user.displayName.toLowerCase().contains(searchQuery)
      ).toList();
    }
    
    // Sort by online status and name
    contacts.sort((a, b) {
      if (a.isOnline != b.isOnline) {
        return b.isOnline ? 1 : -1; // Online users first
      }
      return a.displayName.compareTo(b.displayName);
    });
    
    return contacts;
  }

  void _onSearchChanged() {
    setState(() {
      _filteredContacts = _getFilteredContacts();
    });
  }

  void _onContactTap(User user) {
    if (widget.multiSelect) {
      setState(() {
        if (_selectedIds.contains(user.id)) {
          _selectedIds.remove(user.id);
        } else {
          _selectedIds.add(user.id);
        }
      });
    } else {
      Navigator.of(context).pop(user);
    }
  }

  void _onDone() {
    if (widget.multiSelect) {
      final selectedUsers = widget.contacts
          .where((user) => _selectedIds.contains(user.id))
          .toList();
      Navigator.of(context).pop(selectedUsers);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.7,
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
                  Expanded(
                    child: Text(
                      widget.title ?? (widget.multiSelect ? 'Select Contacts' : 'Choose Contact'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (widget.multiSelect && _selectedIds.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_selectedIds.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            
            // Search bar
            Container(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search contacts...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                        },
                      )
                    : null,
                ),
              ),
            ),
            
            // Contact list
            Expanded(
              child: _filteredContacts.isEmpty 
                ? _buildEmptyState()
                : ListView.builder(
                    itemCount: _filteredContacts.length,
                    itemBuilder: (context, index) {
                      final user = _filteredContacts[index];
                      final isSelected = _selectedIds.contains(user.id);
                      
                      return ListTile(
                        leading: Stack(
                          children: [
                            UserAvatar(
                              name: user.displayName,
                              size: 48,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: user.isOnline ? Colors.green : Colors.grey,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                        title: Text(
                          user.displayName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          user.isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            color: user.isOnline ? Colors.green : Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                        trailing: widget.multiSelect
                          ? Checkbox(
                              value: isSelected,
                              onChanged: (_) => _onContactTap(user),
                            )
                          : const Icon(Icons.arrow_forward_ios, size: 16),
                        onTap: () => _onContactTap(user),
                        selected: isSelected,
                      );
                    },
                  ),
            ),
            
            // Action buttons for multi-select
            if (widget.multiSelect)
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
                      onPressed: _selectedIds.isEmpty ? null : _onDone,
                      child: Text(
                        _selectedIds.isEmpty 
                          ? 'Select contacts' 
                          : 'Done (${_selectedIds.length})',
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final hasSearch = _searchController.text.isNotEmpty;
    
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              hasSearch ? Icons.search_off : Icons.contacts,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              hasSearch ? 'No contacts found' : 'No contacts yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              hasSearch 
                ? 'Try adjusting your search'
                : 'Add contacts by scanning QR codes',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[500],
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
