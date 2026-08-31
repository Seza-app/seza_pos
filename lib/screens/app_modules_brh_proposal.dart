part of 'app_modules.dart';

/// Product/partnership proposal. It intentionally makes no claim of BRH,
/// PRONAP, bank, or national-rail approval or integration.
class SezaPayNationalProposalScreen extends StatelessWidget {
  const SezaPayNationalProposalScreen({super.key});

  static const _navy = Color(0xFF020617);
  static const _panel = Color(0xFF0B1220);
  static const _line = Color(0xFF1E293B);
  static const _blue = Color(0xFF38BDF8);
  static const _green = Color(0xFF34D399);
  static const _text = Color(0xFFE2E8F0);
  static const _muted = Color(0xFF94A3B8);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _navy,
      appBar: AppBar(
        backgroundColor: _navy,
        title: const Text('SezaPay National Infrastructure'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
        children: [
          _hero(),
          const SizedBox(height: 16),
          _notice(),
          const SizedBox(height: 24),
          _section(
            'The Problem',
            'Cash dependence, fragmented acceptance tools and limited merchant reconciliation make it harder for Haitian businesses and customers to participate in the digital economy.',
          ),
          _section(
            'Haiti’s Payment Transformation',
            'A nationwide acceptance layer can help merchants accept authorized digital payments consistently while keeping banks, payment processors and public infrastructure in their proper roles.',
          ),
          _section(
            'The SezaPay Solution',
            'SezaPay is designed as a commercial merchant, POS, API and digital acceptance layer. It connects business workflows to authorized payment rails; it does not seek to replace BRH infrastructure.',
          ),
          _productGrid(),
          _section(
            'National POS Network',
            'A shared merchant POS foundation for restaurants, retail, hotels, pharmacies, gas stations, transportation, airports, government/service payments, small businesses and enterprise merchants.',
          ),
          _section(
            'Merchant Platform',
            'Merchant dashboards bring transaction history, receipts, refunds, staff and location management, terminal inventory, settlement, reconciliation and analytics into one operating surface.',
          ),
          _section(
            'Payment Gateway',
            'API-first acceptance for Haitian websites and apps: hosted checkout, payment links, payment requests, QR flows, signed webhooks, transaction verification and idempotent requests.',
          ),
          _section(
            'QR Payments',
            'Merchant QR and dynamic QR flows can initiate authorized payment requests, return clear payment confirmation and generate receipts where an approved QR rail is available.',
          ),
          _section(
            'Airport Deployment',
            'Airport merchant POS, kiosks, parking and passenger-service payments are one deployment vertical. Airport information remains a separate domain with its own authorized aviation data sources.',
          ),
          _section(
            'Interoperability',
            'Architecture prepared for integration with national payment rails and regulated financial institutions. Provider adapters allow an authorized rail to be added without rewriting POS or merchant applications.',
          ),
          _section(
            'Security',
            'TLS, role-based access, terminal registration, encrypted secrets, tokenized payment flows, signed callbacks, replay protection, rate limits, risk hooks, transaction limits and immutable audit trails are the platform baseline.',
          ),
          _section(
            'Financial Inclusion',
            'Standardized acceptance tools, HTG-first transactions, QR capability and merchant digitization can reduce cash dependence and broaden participation in authorized digital payment services.',
          ),
          _architecture(),
          _collaboration(),
          _roadmap(),
        ],
      ),
    );
  }

  Widget _hero() => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        colors: [Color(0xFF0C4A6E), Color(0xFF0F172A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: .35)),
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Pill(label: 'PROPOSAL • INTEROPERABILITY READY'),
        SizedBox(height: 18),
        Text(
          'SezaPay — Digital Payment Infrastructure for Haiti',
          style: TextStyle(fontSize: 29, height: 1.12, fontWeight: FontWeight.w900, color: Colors.white),
        ),
        SizedBox(height: 12),
        Text(
          'Connecting merchants, consumers and authorized payment rails through one interoperable platform.',
          style: TextStyle(fontSize: 16, height: 1.45, color: Color(0xFFBAE6FD)),
        ),
      ],
    ),
  );

  Widget _notice() => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: const Color(0xFF172554), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF1D4ED8))),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: _blue),
        SizedBox(width: 10),
        Expanded(child: Text('This is a proposed collaboration and integration opportunity. SezaPay is not represented as BRH-approved, BRH-integrated, a BRH partner, PRONAP-integrated, or a national payment processor.', style: TextStyle(color: _text, height: 1.38))),
      ],
    ),
  );

  Widget _section(String title, String copy) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text(copy, style: const TextStyle(color: _muted, fontSize: 15, height: 1.45)),
    ]),
  );

  Widget _productGrid() {
    const products = [
      ('SezaPay POS', 'Nationwide merchant payment acceptance'),
      ('SezaPay Merchant', 'Dashboard, staff, receipts, settlement and analytics'),
      ('SezaPay Payment Gateway', 'APIs, hosted checkout, links and webhooks'),
      ('SezaPay QR', 'Merchant and customer payment-request flows'),
      ('SezaPay Airport', 'Merchant POS and airport-service payment integration'),
      ('Airport Digital Platform', 'Separate arrivals, departures, gates and announcements domain'),
      ('SezaPay Platform / Admin', 'Onboarding, organizations, roles, providers, risk and health'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: products.map((item) => SizedBox(width: 250, child: _productCard(item.$1, item.$2))).toList(),
      ),
    );
  }

  Widget _productCard(String title, String description) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(16), border: Border.all(color: _line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Icon(Icons.hub_rounded, color: _green),
      const SizedBox(height: 10),
      Text(title, style: const TextStyle(color: _text, fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(description, style: const TextStyle(color: _muted, height: 1.3)),
    ]),
  );

  Widget _architecture() => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: _line)),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Technical Architecture', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
        SizedBox(height: 12),
        Text('Payment Request\n↓\nPayment Orchestrator\n↓\nProvider Adapter Layer\n├─ Bank\n├─ Authorized PSP\n├─ Card Network\n├─ QR Rail\n└─ Future authorized national rail\n↓\nTransaction Ledger\n↓\nSettlement & Reconciliation', style: TextStyle(color: _blue, fontFamily: 'monospace', height: 1.35)),
        SizedBox(height: 14),
        Text('Supporting services: Merchant, Terminal/POS, Customer, Settlement, Reconciliation, Risk/Fraud, Notification, Webhook, Audit and Reporting.', style: TextStyle(color: _muted, height: 1.4)),
      ]),
    ),
  );

  Widget _collaboration() => Container(
    margin: const EdgeInsets.only(bottom: 24),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: const Color(0xFF052E2B), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF047857))),
    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Proposed Collaboration with the Banque de la République d’Haïti', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
      SizedBox(height: 10),
      Text('SezaPay seeks to explore collaboration around payment-system modernization, merchant digitization, interoperability, payment acceptance, financial inclusion, POS infrastructure, digital payment adoption, technical integration with authorized payment infrastructure and nationwide merchant enablement.', style: TextStyle(color: Color(0xFFD1FAE5), height: 1.42)),
      SizedBox(height: 10),
      Text('SezaPay is complementary to public financial infrastructure: it provides the merchant, POS, API and digital acceptance layer that can connect businesses and consumers to authorized payment rails.', style: TextStyle(color: _green, fontWeight: FontWeight.w700, height: 1.42)),
    ]),
  );

  Widget _roadmap() => _section(
    'Roadmap',
    '1. Establish the governed ledger, lifecycle and provider contracts. 2. Connect authorized providers after due diligence and approval. 3. Pilot merchant POS, QR and gateway acceptance. 4. Expand reconciliation, risk operations and nationwide merchant enablement. 5. Explore authorized national-rail interoperability when available.',
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: const Color(0x2238BDF8), borderRadius: BorderRadius.circular(99), border: Border.all(color: const Color(0xFF38BDF8))),
    child: Text(label, style: const TextStyle(color: Color(0xFFBAE6FD), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .5)),
  );
}
