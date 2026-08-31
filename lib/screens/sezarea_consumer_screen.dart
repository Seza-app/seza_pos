import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:seza_pos/sezarea/financial_models.dart';

/// Existing Sezarea consumer entry point. It intentionally has no merchant
/// dashboard, POS, settlement, compliance, terminal, or reseller controls.
class SezaReaConsumerScreen extends StatefulWidget {
  const SezaReaConsumerScreen({super.key});

  @override
  State<SezaReaConsumerScreen> createState() => _SezaReaConsumerScreenState();
}

class _SezaReaConsumerScreenState extends State<SezaReaConsumerScreen> {
  int _destination = 0;
  bool _showAccumulation = false;

  void _select(int index) => setState(() {
    _destination = index;
    _showAccumulation = false;
  });

  void _openAccumulation() => setState(() {
    _destination = 0;
    _showAccumulation = true;
  });

  void _closeAccumulation() => setState(() => _showAccumulation = false);

  void _unavailable(String capability) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$capability sera disponible après la connexion à un fournisseur autorisé.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      _HomePage(
        onSelect: _select,
        onAccumulation: _openAccumulation,
        onUnavailable: _unavailable,
      ),
      _CardPage(onUnavailable: _unavailable),
      _SendPage(onUnavailable: _unavailable),
      const _ActivityPage(),
      _ProfilePage(onUnavailable: _unavailable),
    ];

    return Scaffold(
      backgroundColor: _SezaReaColors.background,
      body: SafeArea(
        child: _showAccumulation
            ? _AccumulationPage(
                onBack: _closeAccumulation,
                onUnavailable: _unavailable,
              )
            : pages[_destination],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _destination,
        onDestinationSelected: _select,
        backgroundColor: Colors.white,
        indicatorColor: _SezaReaColors.blueSoft,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.credit_card_outlined),
            selectedIcon: Icon(Icons.credit_card_rounded),
            label: 'Carte',
          ),
          NavigationDestination(
            icon: Icon(Icons.send_outlined),
            selectedIcon: Icon(Icons.send_rounded),
            label: 'Envoyer',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Activité',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.onSelect,
    required this.onAccumulation,
    required this.onUnavailable,
  });

  final ValueChanged<int> onSelect;
  final VoidCallback onAccumulation;
  final ValueChanged<String> onUnavailable;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
    children: [
      const _WelcomeCard(),
      const SizedBox(height: 18),
      const _SezaReaFlipCard(key: Key('sezarea-home-flip-card')),
      const SizedBox(height: 18),
      const _AccountCard(),
      const SizedBox(height: 24),
      const Text('De quoi avez-vous besoin ?', style: _SezaReaText.heading),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: .92,
        children: [
          _ActionTile(
            icon: Icons.south_west_rounded,
            label: 'Retrait',
            onTap: () => onUnavailable('Les retraits'),
          ),
          _ActionTile(
            icon: Icons.add_card_rounded,
            label: 'Accumulation',
            onTap: onAccumulation,
          ),
          _ActionTile(
            icon: Icons.network_cell_rounded,
            label: 'Crédit &\ninternet',
            onTap: () => onUnavailable('Le crédit et internet'),
          ),
          _ActionTile(
            icon: Icons.receipt_long_rounded,
            label: 'Payer une\nfacture',
            onTap: () => onUnavailable('Le paiement de facture'),
          ),
          _ActionTile(
            icon: Icons.sim_card_outlined,
            label: 'eSIM',
            onTap: () => onUnavailable('L’eSIM'),
          ),
          _ActionTile(
            icon: Icons.send_rounded,
            label: 'Envoyer de\nl’argent',
            onTap: () => onSelect(2),
          ),
          _ActionTile(
            icon: Icons.account_balance_outlined,
            label: 'Ouvrir un\ncompte',
            onTap: () => onUnavailable('L’ouverture de compte'),
          ),
          _ActionTile(
            icon: Icons.qr_code_rounded,
            label: 'Pay',
            onTap: () => onUnavailable('Le paiement marchand'),
          ),
          _ActionTile(
            icon: Icons.credit_card_rounded,
            label: 'Digital\ncard',
            onTap: () => onSelect(1),
          ),
        ],
      ),
      const SizedBox(height: 20),
      const _PrivacyCard(),
    ],
  );
}

enum _AccumulationCurrency { usd, htg }

enum _AccumulationMethod { bankCard, monCash, natCash, cashAgent, transfer }

class _AccumulationPage extends StatefulWidget {
  const _AccumulationPage({required this.onBack, required this.onUnavailable});

  final VoidCallback onBack;
  final ValueChanged<String> onUnavailable;

  @override
  State<_AccumulationPage> createState() => _AccumulationPageState();
}

class _AccumulationPageState extends State<_AccumulationPage> {
  final TextEditingController _amountController = TextEditingController();
  _AccumulationCurrency _currency = _AccumulationCurrency.usd;
  _AccumulationMethod? _method;

  bool get _hasValidAmount {
    final value = double.tryParse(_amountController.text.replaceAll(',', '.'));
    return value != null && value > 0;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _showHelp() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Choisissez une source et un montant. Le taux et les frais seront confirmés avant toute autorisation.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const balance = sezaReaPreviewBalance;
    final isUsd = _currency == _AccumulationCurrency.usd;
    final canContinue = _method != null && _hasValidAmount;

    return ListView(
      key: const Key('sezarea-accumulation-page'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Row(
          children: [
            IconButton.filledTonal(
              key: const Key('accumulation-back-button'),
              onPressed: widget.onBack,
              tooltip: 'Retour',
              style: IconButton.styleFrom(
                backgroundColor: _SezaReaColors.blueSoft,
                foregroundColor: _SezaReaColors.blue,
              ),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Accumulation', style: _SezaReaText.title),
            ),
            IconButton(
              onPressed: _showHelp,
              tooltip: 'Aide sur l’accumulation',
              icon: const Icon(
                Icons.info_outline_rounded,
                color: _SezaReaColors.blue,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Vos soldes', style: _SezaReaText.cardTitle),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _BalancePosition(
                      code: 'USD',
                      value: balance.usdMinor == 0 ? r'$0.00' : '—',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BalancePosition(
                      code: 'HTG',
                      value: balance.htgMinor == 0 ? 'HTG 0.00' : '—',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('Devise à recevoir', style: _SezaReaText.heading),
        const SizedBox(height: 10),
        SegmentedButton<_AccumulationCurrency>(
          segments: const [
            ButtonSegment(value: _AccumulationCurrency.usd, label: Text('USD')),
            ButtonSegment(value: _AccumulationCurrency.htg, label: Text('HTG')),
          ],
          selected: {_currency},
          showSelectedIcon: false,
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? _SezaReaColors.blue
                  : Colors.white,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? Colors.white
                  : _SezaReaColors.ink,
            ),
            side: WidgetStateProperty.all(
              const BorderSide(color: _SezaReaColors.blue),
            ),
          ),
          onSelectionChanged: (selection) {
            setState(() => _currency = selection.first);
          },
        ),
        const SizedBox(height: 24),
        const Text(
          'Comment voulez-vous ajouter de l’argent ?',
          style: _SezaReaText.heading,
        ),
        const SizedBox(height: 12),
        _FundingMethodTile(
          icon: Icons.account_balance_outlined,
          title: 'Banque / Carte',
          selected: _method == _AccumulationMethod.bankCard,
          onTap: () => setState(() => _method = _AccumulationMethod.bankCard),
        ),
        _FundingMethodTile(
          icon: Icons.phone_android_rounded,
          title: 'MonCash',
          selected: _method == _AccumulationMethod.monCash,
          onTap: () => setState(() => _method = _AccumulationMethod.monCash),
        ),
        _FundingMethodTile(
          icon: Icons.phone_iphone_rounded,
          title: 'NatCash',
          selected: _method == _AccumulationMethod.natCash,
          onTap: () => setState(() => _method = _AccumulationMethod.natCash),
        ),
        _FundingMethodTile(
          icon: Icons.storefront_outlined,
          title: 'Espèces / Agent',
          selected: _method == _AccumulationMethod.cashAgent,
          onTap: () => setState(() => _method = _AccumulationMethod.cashAgent),
        ),
        _FundingMethodTile(
          icon: Icons.people_alt_outlined,
          title: 'Transfert d’un autre utilisateur Sezarea',
          selected: _method == _AccumulationMethod.transfer,
          onTap: () => setState(() => _method = _AccumulationMethod.transfer),
        ),
        const SizedBox(height: 16),
        const Text('Montant', style: _SezaReaText.heading),
        const SizedBox(height: 10),
        TextField(
          key: const Key('accumulation-amount-field'),
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
          ],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: '0.00',
            prefixText: isUsd ? r'$ ' : 'HTG ',
            helperText: 'Entrez le montant à ajouter',
          ),
        ),
        const SizedBox(height: 18),
        _SurfaceCard(
          child: Column(
            children: [
              const _QuoteRow(
                label: 'Taux de change',
                value: 'Fourni avant confirmation',
              ),
              const Divider(height: 24),
              const _QuoteRow(
                label: 'Frais',
                value: 'Calculés avant autorisation',
              ),
              const Divider(height: 24),
              _QuoteRow(
                label: 'Vous recevrez',
                value: isUsd ? r'$ —' : 'HTG —',
                emphasized: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('accumulation-continue-button'),
            style: FilledButton.styleFrom(backgroundColor: _SezaReaColors.blue),
            onPressed: canContinue
                ? () => widget.onUnavailable('L’accumulation')
                : null,
            child: const Text('Continuer'),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Le solde sera mis à jour seulement après autorisation et enregistrement de la transaction. Le reçu apparaîtra ensuite dans Activité.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _SezaReaColors.muted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _BalancePosition extends StatelessWidget {
  const _BalancePosition({required this.code, required this.value});

  final String code;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: _SezaReaColors.blueSoft,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          code,
          style: const TextStyle(
            color: _SezaReaColors.blue,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: const TextStyle(
            color: _SezaReaColors.ink,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    ),
  );
}

class _FundingMethodTile extends StatelessWidget {
  const _FundingMethodTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: selected ? _SezaReaColors.blueSoft : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? _SezaReaColors.blue : _SezaReaColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              _RoundIcon(
                icon: icon,
                foreground: _SezaReaColors.blue,
                background: selected ? Colors.white : _SezaReaColors.blueSoft,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: _SezaReaText.cardTitle)),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? _SezaReaColors.blue : _SezaReaColors.muted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _QuoteRow extends StatelessWidget {
  const _QuoteRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: emphasized ? _SezaReaColors.ink : _SezaReaColors.muted,
            fontWeight: emphasized ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            color: emphasized ? _SezaReaColors.blue : _SezaReaColors.ink,
            fontWeight: emphasized ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard();

  void _showNotifications(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Aucune nouvelle notification.')),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: _SezaReaColors.blue,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x241256D8),
              blurRadius: 14,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: const Icon(Icons.near_me_rounded, color: Colors.white, size: 25),
      ),
      const SizedBox(width: 12),
      const Expanded(
        child: Text(
          'Sezarea',
          style: TextStyle(
            color: _SezaReaColors.ink,
            fontSize: 23,
            fontWeight: FontWeight.w900,
            letterSpacing: -.2,
          ),
        ),
      ),
      Material(
        color: Colors.white,
        shape: const CircleBorder(
          side: BorderSide(color: _SezaReaColors.border),
        ),
        child: IconButton(
          onPressed: () => _showNotifications(context),
          tooltip: 'Notifications',
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: _SezaReaColors.ink,
          ),
        ),
      ),
    ],
  );
}

class _SezaReaFlipCard extends StatefulWidget {
  const _SezaReaFlipCard({super.key});

  @override
  State<_SezaReaFlipCard> createState() => _SezaReaFlipCardState();
}

class _SezaReaFlipCardState extends State<_SezaReaFlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  bool get _showingBack => _controller.value >= .5;

  Future<void> _flip() async {
    if (_controller.isAnimating) return;
    if (_controller.value < .5) {
      await _controller.forward();
    } else {
      await _controller.reverse();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Semantics(
        button: true,
        label: _showingBack
            ? 'Dos de la carte du client anonyme. Touchez pour voir le recto.'
            : 'Recto de la carte du client anonyme. Touchez pour voir le verso.',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _flip,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final angle = _controller.value * math.pi;
              final showBack = angle >= math.pi / 2;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0014)
                  ..rotateY(angle),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(showBack ? math.pi : 0),
                  child: showBack
                      ? const _SezaReaCardBack()
                      : const _SezaReaCardFront(),
                ),
              );
            },
          ),
        ),
      ),
      const SizedBox(height: 9),
      const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.threed_rotation_rounded,
            size: 15,
            color: _SezaReaColors.muted,
          ),
          SizedBox(width: 6),
          Text(
            'Touchez la carte pour la retourner',
            style: TextStyle(
              color: _SezaReaColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ],
  );
}

class _SezaReaCardShell extends StatelessWidget {
  const _SezaReaCardShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.586,
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330A2D78),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF082A68), Color(0xFF1256D8), Color(0xFF6336C8)],
              stops: [0, .58, 1],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Positioned(
                right: -70,
                top: -95,
                child: _CardGlow(size: 220, color: Color(0x3377F0D0)),
              ),
              const Positioned(
                left: -80,
                bottom: -120,
                child: _CardGlow(size: 230, color: Color(0x294BE4FF)),
              ),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class _CardGlow extends StatelessWidget {
  const _CardGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 34),
    ),
  );
}

class _SezaReaCardFront extends StatelessWidget {
  const _SezaReaCardFront();

  @override
  Widget build(BuildContext context) => _SezaReaCardShell(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.near_me_rounded, color: Colors.white, size: 22),
              SizedBox(width: 7),
              Text(
                'CLIENT ANONYME',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  letterSpacing: .2,
                ),
              ),
              Spacer(),
              _CardStatusBadge(),
            ],
          ),
          const Spacer(),
          const Row(
            children: [
              _CardChip(),
              SizedBox(width: 10),
              Icon(Icons.contactless_rounded, color: Colors.white70, size: 28),
            ],
          ),
          const SizedBox(height: 14),
          const FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '••••  ••••  ••••  ————',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.7,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _CardLabelValue(
                  label: 'TITULAIRE',
                  value: 'CARTE NON ÉMISE',
                ),
              ),
              _CardLabelValue(label: 'EXPIRE', value: '— / —'),
            ],
          ),
        ],
      ),
    ),
  );
}

class _SezaReaCardBack extends StatelessWidget {
  const _SezaReaCardBack();

  @override
  Widget build(BuildContext context) => _SezaReaCardShell(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Row(
            children: [
              Text(
                'CLIENT ANONYME',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
              Spacer(),
              Text(
                'PROGRAMME À CONNECTER',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w800,
                  fontSize: 9,
                  letterSpacing: .7,
                ),
              ),
            ],
          ),
        ),
        Container(height: 42, color: const Color(0xE6000714)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SIGNATURE AUTORISÉE',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .7,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F8FC),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Text(
                        'NON ÉMISE',
                        style: TextStyle(
                          color: _SezaReaColors.muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Text(
                      'CVV  •••',
                      style: TextStyle(
                        color: _SezaReaColors.ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Aucune donnée de carte réelle avant émission par un programme autorisé.',
                maxLines: 2,
                style: TextStyle(
                  color: Color(0xFFD6E8FF),
                  fontSize: 10,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CardChip extends StatelessWidget {
  const _CardChip();

  @override
  Widget build(BuildContext context) => Container(
    width: 43,
    height: 31,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFE69B), Color(0xFFC89B35)],
      ),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: const Color(0x99FFFFFF)),
    ),
    child: const Icon(
      Icons.grid_view_rounded,
      size: 18,
      color: Color(0xFF765A1B),
    ),
  );
}

class _CardStatusBadge extends StatelessWidget {
  const _CardStatusBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x26FFFFFF),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0x33FFFFFF)),
    ),
    child: const Text(
      'NON ÉMISE',
      style: TextStyle(
        color: Colors.white,
        fontSize: 9,
        fontWeight: FontWeight.w900,
        letterSpacing: .4,
      ),
    ),
  );
}

class _CardLabelValue extends StatelessWidget {
  const _CardLabelValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          color: Colors.white60,
          fontSize: 8,
          fontWeight: FontWeight.w800,
          letterSpacing: .8,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: .4,
        ),
      ),
    ],
  );
}

class _AccountCard extends StatelessWidget {
  const _AccountCard();

  @override
  Widget build(BuildContext context) {
    const balance = sezaReaPreviewBalance;
    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              _RoundIcon(
                icon: Icons.account_balance_wallet_outlined,
                foreground: _SezaReaColors.blue,
                background: _SezaReaColors.blueSoft,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text('Mon compte', style: _SezaReaText.cardTitle),
              ),
              _StatusPill(label: 'NON CONNECTÉ'),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Available balance',
            style: TextStyle(
              color: _SezaReaColors.muted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Connectez votre compte',
            style: TextStyle(
              color: _SezaReaColors.ink,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Currency(
                  label: 'USD balance',
                  value: balance.usdMinor == 0 ? 'US\$ 0.00' : '—',
                ),
              ),
              Container(width: 1, height: 38, color: _SezaReaColors.border),
              Expanded(
                child: _Currency(
                  label: 'HTG balance',
                  value: balance.htgMinor == 0 ? 'HTG 0.00' : '—',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Currency extends StatelessWidget {
  const _Currency({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: const TextStyle(color: _SezaReaColors.muted, fontSize: 12),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(
          color: _SezaReaColors.ink,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _SezaReaColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _RoundIcon(
              icon: icon,
              foreground: _SezaReaColors.blue,
              background: _SezaReaColors.blueSoft,
            ),
            const SizedBox(height: 9),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _SezaReaColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard();
  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RoundIcon(
          icon: Icons.my_location_outlined,
          foreground: _SezaReaColors.blue,
          background: _SezaReaColors.blueSoft,
        ),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Votre position reste privée',
                style: _SezaReaText.cardTitle,
              ),
              SizedBox(height: 4),
              Text(
                'Aucune donnée de localisation n’est affichée ou partagée sans votre consentement.',
                style: TextStyle(color: _SezaReaColors.muted, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CardPage extends StatelessWidget {
  const _CardPage({required this.onUnavailable});
  final ValueChanged<String> onUnavailable;
  @override
  Widget build(BuildContext context) => _PageList(
    title: 'Digital card',
    subtitle: 'Votre centre de contrôle de carte',
    children: [
      const _SezaReaFlipCard(key: Key('sezarea-card-page-flip-card')),
      const SizedBox(height: 16),
      const _SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Card availability', style: _SezaReaText.cardTitle),
            SizedBox(height: 6),
            Text(
              'Aucune carte n’a été émise. Numéro, date d’expiration, CVV, réseau, émetteur, tokenisation et wallets numériques restent indisponibles jusqu’à la connexion d’un programme autorisé.',
              style: TextStyle(color: _SezaReaColors.muted, height: 1.4),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _SurfaceCard(
        child: Column(
          children: [
            _SettingsRow(
              icon: Icons.lock_outline_rounded,
              title: 'Freeze card',
              detail: 'Disponible après émission',
              onTap: () => onUnavailable('Le contrôle de carte'),
            ),
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.tune_rounded,
              title: 'Spending limits',
              detail: 'Définis par le programme de carte',
              onTap: () => onUnavailable('Les limites'),
            ),
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.language_rounded,
              title: 'Online payments',
              detail: 'Aucun programme connecté',
              onTap: () => onUnavailable('Les contrôles en ligne'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const Text('Card transactions', style: _SezaReaText.heading),
      const SizedBox(height: 10),
      const _EmptyState(
        icon: Icons.credit_card_off_outlined,
        title: 'No card transactions yet',
        detail:
            'Les transactions apparaîtront après l’activation d’une carte autorisée.',
      ),
    ],
  );
}

class _SendPage extends StatelessWidget {
  const _SendPage({required this.onUnavailable});
  final ValueChanged<String> onUnavailable;
  @override
  Widget build(BuildContext context) => _PageList(
    title: 'Envoyer de l’argent',
    subtitle: 'Transfert entre comptes vérifiés',
    children: [
      const _SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Destinataire', style: _SezaReaText.cardTitle),
            SizedBox(height: 8),
            TextField(
              enabled: false,
              decoration: InputDecoration(
                hintText: 'Compte ou contact vérifié',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            SizedBox(height: 16),
            Text('Montant', style: _SezaReaText.cardTitle),
            SizedBox(height: 8),
            TextField(
              enabled: false,
              decoration: InputDecoration(
                hintText: '0.00',
                prefixText: 'US\$ ',
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () => onUnavailable('Les transferts'),
          child: const Text('Continuer'),
        ),
      ),
      const SizedBox(height: 14),
      const _PrivacyCard(),
    ],
  );
}

class _ActivityPage extends StatelessWidget {
  const _ActivityPage();
  @override
  Widget build(BuildContext context) => _PageList(
    title: 'Activité',
    subtitle: 'Demandes, reçus SezaPay et historique d’assistance',
    children: [
      const TextField(
        enabled: false,
        decoration: InputDecoration(
          hintText: 'Rechercher une transaction',
          prefixIcon: Icon(Icons.search_rounded),
        ),
      ),
      const SizedBox(height: 18),
      const _EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Aucune activité',
        detail:
            'Les transactions et reçus vérifiés apparaîtront ici après la connexion de votre compte.',
      ),
    ],
  );
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({required this.onUnavailable});
  final ValueChanged<String> onUnavailable;
  @override
  Widget build(BuildContext context) => _PageList(
    title: 'Profil',
    subtitle: 'Préférences et protection du compte',
    children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _SezaReaColors.blue,
          borderRadius: BorderRadius.circular(26),
        ),
        child: const Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Color(0x334BE4FF),
              child: Icon(Icons.person_rounded, color: Colors.white, size: 30),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Client Sezarea',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Connexion requise',
                    style: TextStyle(color: Color(0xFFD6E8FF)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _SurfaceCard(
        child: Column(
          children: [
            _SettingsRow(
              icon: Icons.language_rounded,
              title: 'Langue',
              detail: 'Français',
              onTap: () => onUnavailable('Le choix de langue'),
            ),
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              detail: 'Gérez vos alertes de sécurité',
              onTap: () => onUnavailable('Les notifications'),
            ),
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.privacy_tip_outlined,
              title: 'Confidentialité',
              detail: 'Contrôles de position et de données',
              onTap: () => onUnavailable('Les contrôles de confidentialité'),
            ),
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.support_agent_rounded,
              title: 'Aide et assistance',
              detail: 'Obtenir de l’aide ou ouvrir un litige',
              onTap: () => onUnavailable('L’assistance'),
            ),
            const Divider(height: 1),
            _SettingsRow(
              icon: Icons.shield_outlined,
              title: 'Centre de sécurité',
              detail: 'Conseils et contacts de sécurité',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const _SecurityPage()),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _SecurityPage extends StatelessWidget {
  const _SecurityPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _SezaReaColors.background,
    appBar: AppBar(
      backgroundColor: _SezaReaColors.background,
      title: const Text('Centre de sécurité'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFFE8425D),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _RoundIcon(
                icon: Icons.location_on_outlined,
                foreground: Colors.white,
                background: Color(0x33FFFFFF),
              ),
              const SizedBox(height: 20),
              const Text(
                'Besoin d’aide urgente ?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'L’assistance et les contacts d’urgence nécessitent un compte connecté et un service activé.',
                style: TextStyle(color: Color(0xFFFFE5EA), height: 1.35),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Le service SOS n’est pas encore connecté.'),
                  ),
                ),
                child: const Text('Contacter le support'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text('Restez-vous en sécurité', style: _SezaReaText.heading),
        const SizedBox(height: 12),
        const _SafetyTip(
          icon: Icons.forum_outlined,
          title: 'Restez en public',
          detail:
              'Utilisez le chat public et évitez de changer d’endroit dans le chat.',
        ),
        const _SafetyTip(
          icon: Icons.verified_user_outlined,
          title: 'Vérifiez l’agent',
          detail:
              'Comparez les informations de l’agent vérifié avant toute transaction.',
        ),
        const _SafetyTip(
          icon: Icons.pin_outlined,
          title: 'Vérifiez ensemble',
          detail:
              'Ne partagez jamais un PIN avant que les parties confirment leur arrivée.',
        ),
        const _SafetyTip(
          icon: Icons.receipt_long_outlined,
          title: 'Utilisez la confirmation SezaPay',
          detail:
              'La transaction est terminée seulement quand le reçu apparaît dans l’application.',
        ),
      ],
    ),
  );
}

class _SafetyTip extends StatelessWidget {
  const _SafetyTip({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title;
  final String detail;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: _SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoundIcon(
            icon: icon,
            foreground: _SezaReaColors.teal,
            background: const Color(0xFFE4FAF5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _SezaReaText.cardTitle),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: const TextStyle(
                    color: _SezaReaColors.muted,
                    height: 1.35,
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

class _PageList extends StatelessWidget {
  const _PageList({
    required this.title,
    required this.subtitle,
    required this.children,
  });
  final String title;
  final String subtitle;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
    children: [
      Text(title, style: _SezaReaText.title),
      const SizedBox(height: 5),
      Text(subtitle, style: const TextStyle(color: _SezaReaColors.muted)),
      const SizedBox(height: 22),
      ...children,
    ],
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 4),
    onTap: onTap,
    leading: _RoundIcon(
      icon: icon,
      foreground: _SezaReaColors.blue,
      background: _SezaReaColors.blueSoft,
    ),
    title: Text(title, style: _SezaReaText.cardTitle),
    subtitle: Text(detail, style: const TextStyle(color: _SezaReaColors.muted)),
    trailing: const Icon(
      Icons.chevron_right_rounded,
      color: _SezaReaColors.muted,
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title;
  final String detail;
  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Row(
      children: [
        _RoundIcon(
          icon: icon,
          foreground: _SezaReaColors.blue,
          background: _SezaReaColors.blueSoft,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _SezaReaText.cardTitle),
              const SizedBox(height: 4),
              Text(
                detail,
                style: const TextStyle(
                  color: _SezaReaColors.muted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _SezaReaColors.border),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A19325C),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: child,
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.foreground,
    required this.background,
  });
  final IconData icon;
  final Color foreground;
  final Color background;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(13),
    ),
    child: SizedBox(
      width: 38,
      height: 38,
      child: Icon(icon, color: foreground, size: 21),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _SezaReaColors.blueSoft,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Text(
        label,
        style: const TextStyle(
          color: _SezaReaColors.blue,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    ),
  );
}

abstract final class _SezaReaColors {
  static const background = Color(0xFFF7F9FD);
  static const blue = Color(0xFF1256D8);
  static const blueSoft = Color(0xFFE7F0FF);
  static const teal = Color(0xFF159A87);
  static const ink = Color(0xFF17233D);
  static const muted = Color(0xFF64748B);
  static const border = Color(0xFFE1E8F3);
}

abstract final class _SezaReaText {
  static const title = TextStyle(
    color: _SezaReaColors.ink,
    fontSize: 29,
    fontWeight: FontWeight.w900,
  );
  static const heading = TextStyle(
    color: _SezaReaColors.ink,
    fontSize: 19,
    fontWeight: FontWeight.w900,
  );
  static const cardTitle = TextStyle(
    color: _SezaReaColors.ink,
    fontWeight: FontWeight.w800,
  );
}
