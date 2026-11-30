import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../widgets.dart';

/// Edit sheet in the iOS pattern: Cancel on the left, Done on the right.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _bloodTypes = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _phone, _dob;
  String? _blood;
  final _values = <String, String>{}; // filled by each field's onSaved
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final u = context.read<AppState>().currentUser!;
    _name = TextEditingController(text: u.name);
    _phone = TextEditingController(text: u.phone);
    _dob = TextEditingController(text: u.dateOfBirth);
    _blood = _bloodTypes.contains(u.bloodType) ? u.bloodType : null;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _dob.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await pickDate(
      context,
      initial: DateTime(2004, 3, 14),
      min: DateTime(1920),
      max: now,
    );
    if (picked != null) {
      _dob.text = '${picked.day} ${monthShort(picked)} ${picked.year}';
    }
  }

  Future<void> _save() async {
    final form = _form.currentState!;
    if (!form.validate()) return;
    form.save(); // calls every field's onSaved
    setState(() => _saving = true);
    final error = await context.read<AppState>().updateProfile(
      name: _values['name']!,
      phone: _values['phone']!,
      dateOfBirth: _values['dateOfBirth']!,
      bloodType: _values['bloodType']!,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) return showMessage(context, error, error: true);
    Navigator.pop(
      context,
      true,
    ); // return data: tells the profile screen it was saved
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        leadingWidth: 90,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        actions: [
          _saving
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: CupertinoActivityIndicator(),
                )
              : TextButton(
                  onPressed: _save,
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
          const SizedBox(width: 4),
        ],
      ),
      body: Form(
        key: _form,
        // Not a lazy ListView: every field must be built so Form.validate() checks all of them.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionLabel('Full name'),
              TextFormField(
                controller: _name,
                onSaved: (v) => _values['name'] = v!.trim(),
                decoration: const InputDecoration(hintText: 'Full name'),
                textCapitalization: TextCapitalization.words,
                validator: (v) => (v == null || v.trim().length < 3)
                    ? 'Enter your full name'
                    : null,
              ),
              const SectionLabel('Phone'),
              TextFormField(
                controller: _phone,
                onSaved: (v) => _values['phone'] = v!.trim(),
                decoration: const InputDecoration(hintText: '07X XXX XXXX'),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                  if (digits.isEmpty) return null; // optional
                  return RegExp(r'^07[789]\d{7}$').hasMatch(digits)
                      ? null
                      : 'Enter a Jordanian mobile number, like 079 512 3480';
                },
              ),
              const SectionLabel('Date of birth'),
              TextFormField(
                controller: _dob,
                onSaved: (v) => _values['dateOfBirth'] = v!.trim(),
                readOnly: true,
                onTap: _pickDate,
                decoration: const InputDecoration(
                  hintText: 'Choose a date',
                  suffixIcon: Icon(CupertinoIcons.calendar),
                ),
              ),
              const SectionLabel('Blood type'),
              DropdownButtonFormField<String>(
                initialValue: _blood,
                hint: const Text('Choose'),
                items: [
                  for (final b in _bloodTypes)
                    DropdownMenuItem(value: b, child: Text(b)),
                ],
                onChanged: (v) => setState(() => _blood = v),
                onSaved: (v) => _values['bloodType'] = v ?? '',
                borderRadius: BorderRadius.circular(12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
