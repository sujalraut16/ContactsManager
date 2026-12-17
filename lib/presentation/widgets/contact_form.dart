import 'package:flutter/material.dart';

import '../../domain/contact.dart';

class ContactForm extends StatefulWidget {
  const ContactForm({
    super.key,
    this.initial,
    required this.onSubmit,
  });

  final Contact? initial;
  final Future<void> Function(Contact contact) onSubmit;

  @override
  State<ContactForm> createState() => _ContactFormState();
}

class _ContactFormState extends State<ContactForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _country;
  late final TextEditingController _company;
  late final TextEditingController _age;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _first = TextEditingController(text: c?.firstName);
    _last = TextEditingController(text: c?.lastName);
    _email = TextEditingController(text: c?.email);
    _phone = TextEditingController(text: c?.phone);
    _address = TextEditingController(text: c?.address);
    _city = TextEditingController(text: c?.city);
    _state = TextEditingController(text: c?.state);
    _country = TextEditingController(text: c?.country);
    _company = TextEditingController(text: c?.company);
    _age = TextEditingController(text: c?.age?.toString());
  }

  @override
  void dispose() {
    for (final controller in [
      _first,
      _last,
      _email,
      _phone,
      _address,
      _city,
      _state,
      _country,
      _company,
      _age,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final initial = widget.initial;
    final contact = (initial ??
            Contact(
              localId: '',
              firstName: '',
              lastName: '',
              email: '',
              phone: '',
            ))
        .copyWith(
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      email: _email.text.trim(),
      phone: _phone.text.trim(),
      address: _address.text.trim(),
      city: _city.text.trim(),
      state: _state.text.trim(),
      country: _country.text.trim(),
      company: _company.text.trim(),
      age: int.tryParse(_age.text.trim()),
      updatedAt: DateTime.now(),
    );
    try {
      await widget.onSubmit(contact);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          _field(_first, 'First name', validator: (value) =>
              value == null || value.trim().isEmpty ? 'First name is required' : null),
          _field(_last, 'Last name'),
          _field(_email, 'Email', keyboardType: TextInputType.emailAddress,
              validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) return 'Email is required';
            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
              return 'Enter a valid email';
            }
            return null;
          }),
          _field(_phone, 'Phone', keyboardType: TextInputType.phone,
              validator: (value) {
            final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
            if (digits.length < 7 || digits.length > 15) {
              return 'Enter 7 to 15 digits';
            }
            return null;
          }),
          _field(_address, 'Address'),
          _field(_city, 'City'),
          _field(_state, 'State'),
          _field(_country, 'Country'),
          _field(_company, 'Company'),
          _field(_age, 'Age', keyboardType: TextInputType.number),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            label: Text(_saving ? 'Saving...' : 'Save contact'),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );
}
