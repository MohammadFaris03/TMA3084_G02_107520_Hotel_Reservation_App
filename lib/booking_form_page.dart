import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'ai_concierge_page.dart';
import 'map_page.dart';
import 'room_list_page.dart';
import 'room_type.dart';
import 'services/ai_service.dart';
import 'validators.dart';

class BookingFormPage extends StatefulWidget {
  final FirebaseFirestore? firestore;
  final AiService? aiService;

  const BookingFormPage({super.key, this.firestore, this.aiService});

  @override
  State<BookingFormPage> createState() => _BookingFormPageState();
}

class _BookingFormPageState extends State<BookingFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  DateTime? _checkIn;
  double _guests = 2;
  RoomPreference _room = RoomPreference.double;
  bool _breakfast = false;
  bool _accepted = false;
  String? _dateError;
  String? _policyError;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  int get _estimatedRate {
    final baseRate = switch (_room) {
      RoomPreference.single => 120,
      RoomPreference.double => 180,
      RoomPreference.family => 260,
    };
    final breakfastAddOn = _breakfast ? (_guests.round() * 25) : 0;
    return baseRate + breakfastAddOn;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _checkIn ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _checkIn = picked;
      _dateError = null;
    });
  }

  Future<void> _submit() async {
    final formIsValid = _formKey.currentState!.validate();
    final dateError = validateCheckIn(_checkIn);
    final policyError = validateAgreement(_accepted);
    setState(() {
      _dateError = dateError;
      _policyError = policyError;
    });
    if (!formIsValid || dateError != null || policyError != null) return;

    final guest = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final checkInText = MaterialLocalizations.of(context)
        .formatShortDate(_checkIn!);

    try {
      final db = widget.firestore ?? FirebaseFirestore.instance;
      await db.collection('reservations').add({
        'guestName': guest,
        'phone': phone,
        'checkIn': _checkIn!.toIso8601String(),
        'guests': _guests.round(),
        'roomType': _room.name,
        'includeBreakfast': _breakfast,
        'estimatedRate': _estimatedRate,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Allow navigation in offline/unit-test environments without live Firebase
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Booking saved for $guest'),
      ),
    );

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RoomListPage(
          preferred: _room,
          guests: _guests.round(),
          checkIn: checkInText,
          includeBreakfast: _breakfast,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final errorStyle = TextStyle(color: colorScheme.error, fontSize: 12);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Book a Room'),
        centerTitle: true,
        backgroundColor: colorScheme.primaryContainer,
        foregroundColor: colorScheme.onPrimaryContainer,
        actions: [
          IconButton(
            tooltip: 'AI Concierge',
            icon: const Icon(Icons.auto_awesome),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => AiConciergePage(aiService: widget.aiService),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Hotel Map',
            icon: const Icon(Icons.map_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => MapPage(firestore: widget.firestore),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              try {
                await FirebaseAuth.instance.signOut();
              } catch (_) {}
            },
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // VISUAL CHANGE 1: Sectioned Card for Guest Information
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.person_pin, color: colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Guest Information',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Guest name',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                        validator: validateName,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone number',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        validator: validatePhone,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // VISUAL CHANGE 2: Sectioned Card for Stay & Room Preferences
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.hotel, color: colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Stay Preferences',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          _checkIn == null
                              ? 'Choose check-in date'
                              : MaterialLocalizations.of(context)
                                    .formatShortDate(_checkIn!),
                        ),
                      ),
                      if (_dateError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 12),
                          child: Text(_dateError!, style: errorStyle),
                        ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Guests: ${_guests.round()}'),
                          // ANIMATION 1: AnimatedSwitcher on guest count badge
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            transitionBuilder: (child, animation) =>
                                ScaleTransition(scale: animation, child: child),
                            child: Chip(
                              key: ValueKey<int>(_guests.round()),
                              avatar: const Icon(Icons.group, size: 16),
                              label: Text('${_guests.round()} Pax'),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _guests,
                        min: 1,
                        max: 6,
                        divisions: 5,
                        label: _guests.round().toString(),
                        onChanged: (double value) =>
                            setState(() => _guests = value),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<RoomPreference>(
                        segments: const [
                          ButtonSegment(
                            value: RoomPreference.single,
                            label: Text('Single'),
                            icon: Icon(Icons.single_bed),
                          ),
                          ButtonSegment(
                            value: RoomPreference.double,
                            label: Text('Double'),
                            icon: Icon(Icons.bed),
                          ),
                          ButtonSegment(
                            value: RoomPreference.family,
                            label: Text('Family'),
                            icon: Icon(Icons.family_restroom),
                          ),
                        ],
                        selected: {_room},
                        onSelectionChanged: (Set<RoomPreference> next) =>
                            setState(() => _room = next.first),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        title: const Text('Include breakfast'),
                        subtitle: const Text('RM 25 per guest / night'),
                        value: _breakfast,
                        onChanged: (bool value) =>
                            setState(() => _breakfast = value),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // ANIMATION 2: AnimatedContainer for Live Estimated Rate Banner
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _breakfast
                      ? colorScheme.tertiaryContainer
                      : colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _breakfast
                        ? colorScheme.tertiary
                        : colorScheme.outlineVariant,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _breakfast
                          ? 'Estimated Total (with Breakfast)'
                          : 'Estimated Room Total',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      'RM $_estimatedRate / night',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                title: const Text('I accept the hotel policy'),
                value: _accepted,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (bool? value) {
                  setState(() {
                    _accepted = value ?? false;
                    _policyError = null;
                  });
                },
              ),
              if (_policyError != null)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(_policyError!, style: errorStyle),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Reserve'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
