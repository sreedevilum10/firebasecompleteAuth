import 'package:flutter/material.dart';
import '../services/firebase_auth_service.dart';

class PhoneLoginForm extends StatefulWidget {
  final FirebaseAuthService authService;

  const PhoneLoginForm({Key? key, required this.authService}) : super(key: key);

  @override
  State<PhoneLoginForm> createState() => _PhoneLoginFormState();
}

class _PhoneLoginFormState extends State<PhoneLoginForm> {
  bool _isLoading = false;
  bool _otpSent = false;
  String? _verificationId;
  String? _phoneNumber;
  String? _errorMessage;

  final _countryCodeController = TextEditingController(text: '+91');
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  @override
  void dispose() {
    _countryCodeController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  bool _isValidPhoneNumber(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 7 && digits.length <= 15;
  }

  String _formatPhoneNumber() {
    final countryCode = _countryCodeController.text.trim();
    final phone = _phoneController.text.trim();
    return '$countryCode$phone';
  }

  Future<void> _requestOTP() async {
    if (_phoneController.text.isEmpty) {
      setState(() => _errorMessage = 'Enter phone number');
      return;
    }

    if (!_isValidPhoneNumber(_phoneController.text)) {
      setState(() => _errorMessage = 'Invalid phone number');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final phoneNumber = _formatPhoneNumber();
      _phoneNumber = phoneNumber;
      final verificationId = await widget.authService.sendPhoneOTP(phoneNumber);

      setState(() {
        _verificationId = verificationId;
        _otpSent = true;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OTP sent to $phoneNumber'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      setState(() => _errorMessage = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOTP() async {
    if (_otpController.text.isEmpty || _otpController.text.length < 6) {
      setState(() => _errorMessage = 'Enter valid OTP');
      return;
    }

    if (_verificationId == null || _phoneNumber == null) {
      setState(() => _errorMessage = 'Verification ID missing');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await widget.authService.verifyPhoneOTP(
        phoneNumber: _phoneNumber!,
        verificationId: _verificationId!,
        smsCode: _otpController.text,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone verified successfully'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      setState(() => _errorMessage = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _resetForm() {
    setState(() {
      _otpSent = false;
      _verificationId = null;
      _phoneNumber = null;
      _otpController.clear();
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_otpSent) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Enter Verification Code', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text('OTP sent to $_phoneNumber', style: const TextStyle(color: Colors.grey, fontSize: 14), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.red.shade50, border: Border.all(color: Colors.red.shade300), borderRadius: BorderRadius.circular(8)),
                  child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
                ),
              if (_errorMessage != null) const SizedBox(height: 16),
              TextFormField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, letterSpacing: 4, fontWeight: FontWeight.bold),
                decoration: InputDecoration(labelText: 'OTP Code', prefixIcon: const Icon(Icons.lock), counterText: ''),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _verifyOTP,
                child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Verify OTP'),
              ),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: _isLoading ? null : _resetForm, child: const Text('Change Phone Number')),
            ],
          ),
        ),
      );
    } else {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Phone Number Auth', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.red.shade50, border: Border.all(color: Colors.red.shade300), borderRadius: BorderRadius.circular(8)),
                  child: Text(_errorMessage!, style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
                ),
              if (_errorMessage != null) const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _countryCodeController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(labelText: 'Code', prefixIcon: const Icon(Icons.person)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(labelText: 'Phone', prefixIcon: const Icon(Icons.phone)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _requestOTP,
                child: _isLoading ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Request OTP'),
              ),
            ],
          ),
        ),
      );
    }
  }
}
