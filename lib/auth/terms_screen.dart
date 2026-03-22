import 'package:flutter/material.dart';

/// Screen displaying Terms of Service and Privacy Policy for ZimDrive.
class TermsScreen extends StatelessWidget {
  const TermsScreen({
    super.key,
    this.mode = TermsMode.both,
  });

  final TermsMode mode;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: mode == TermsMode.both ? 2 : 1,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            mode == TermsMode.both ? 'Terms & Privacy' : (mode == TermsMode.terms ? 'Terms of Service' : 'Privacy Policy'),
          ),
          bottom: mode == TermsMode.both
              ? const TabBar(
                  tabs: [
                    Tab(text: 'Terms of Service'),
                    Tab(text: 'Privacy Policy'),
                  ],
                )
              : null,
        ),
        body: mode == TermsMode.both
            ? const TabBarView(
                children: [
                  _TermsOfServiceContent(),
                  _PrivacyPolicyContent(),
                ],
              )
            : mode == TermsMode.terms
                ? const _TermsOfServiceContent()
                : const _PrivacyPolicyContent(),
      ),
    );
  }
}

enum TermsMode { terms, privacy, both }

class _TermsOfServiceContent extends StatelessWidget {
  const _TermsOfServiceContent();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Terms of Service',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 16),
          Text(
            _termsOfService,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _PrivacyPolicyContent extends StatelessWidget {
  const _PrivacyPolicyContent();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Privacy Policy',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 16),
          Text(
            _privacyPolicy,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

const String _termsOfService = '''
Last updated: March 2025

1. Acceptance of Terms
By creating an account and using ZimDrive, you agree to be bound by these Terms of Service. If you do not agree, do not use the service.

2. Description of Service
ZimDrive connects drivers and passengers for ride-sharing. Drivers offer rides; passengers request them. The service is provided as-is and we reserve the right to modify, suspend, or discontinue any part of it.

3. User Accounts
You must provide accurate information when signing up. You are responsible for keeping your account secure and for all activity under your account.

4. Conduct
You agree not to:
• Use the service for any illegal purpose
• Harass, abuse, or harm other users
• Provide false or misleading information
• Circumvent safety or verification systems

5. Fees and Payments
Drivers and passengers agree to any fees displayed before confirming a ride. ZimDrive may charge service fees as described in the app.

6. Liability
ZimDrive acts as a platform connecting users. We are not liable for user conduct, vehicle condition, or incidents during rides. Users use the service at their own risk.

7. Termination
We may suspend or terminate your account for violations of these terms. You may delete your account at any time.

8. Changes
We may update these terms. Continued use after changes constitutes acceptance.
''';

const String _privacyPolicy = '''
Last updated: March 2025

1. Information We Collect
• Account information: name, email, phone
• Profile details: for drivers, vehicle information
• Location data: to match rides and show pick-up/drop-off points
• Usage data: how you use the app

2. How We Use Information
• To provide and improve the ride-sharing service
• To communicate with you about rides and account matters
• To ensure safety and resolve disputes
• To comply with legal obligations

3. Sharing
We share information:
• With other users as needed for rides (e.g., driver sees passenger name and location)
• With authorities when required by law
• With service providers who assist our operations (under strict confidentiality)

4. Data Security
We use reasonable measures to protect your data. No system is 100% secure; you provide information at your own risk.

5. Your Rights
You may access, correct, or delete your account data. Contact us for assistance. You may withdraw consent where applicable.

6. Retention
We retain data as long as your account is active and as required for legal or operational purposes.

7. Children
ZimDrive is not intended for users under 18. We do not knowingly collect data from minors.

8. Contact
For privacy questions, contact us through the app or at the address provided in the app.
''';
