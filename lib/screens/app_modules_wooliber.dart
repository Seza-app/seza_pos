part of 'app_modules.dart';

enum _WooliberRideType {
  moto('Moto', Icons.two_wheeler_rounded, 180, 55),
  compact('Compact', Icons.local_taxi_rounded, 300, 95),
  comfort('Comfort', Icons.directions_car_filled_rounded, 450, 135);

  final String label;
  final IconData icon;
  final double baseFare;
  final double perKm;

  const _WooliberRideType(this.label, this.icon, this.baseFare, this.perKm);
}

class WooliberScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;

  const WooliberScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
  });

  @override
  State<WooliberScreen> createState() => _WooliberScreenState();
}

class _WooliberScreenState extends State<WooliberScreen> {
  static const Color _teal = Color(0xFF14B8A6);

  final _pickupController = TextEditingController();
  final _destinationController = TextEditingController();
  final _phoneController = TextEditingController();

  _WooliberRideType _rideType = _WooliberRideType.compact;
  double _distanceKm = 5;
  double? _estimateHtg;

  @override
  void dispose() {
    _pickupController.dispose();
    _destinationController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _estimateRide() {
    final pickup = _pickupController.text.trim();
    final destination = _destinationController.text.trim();
    if (pickup.isEmpty || destination.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez le depart et la destination.')),
      );
      return;
    }

    final trafficFactor = _distanceKm > 12 ? 1.18 : 1.08;
    setState(() {
      _estimateHtg =
          (_rideType.baseFare + (_rideType.perKm * _distanceKm)) *
          trafficFactor;
    });
  }

  void _requestRide() {
    if (_estimateHtg == null) _estimateRide();
    if (_estimateHtg == null) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Demande Wooliber preparee pour ${_rideType.label}. Dispatch API a connecter.',
        ),
      ),
    );
  }

  String _money(double amount) => '${amount.round()} HTG';

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: _teal),
      filled: true,
      fillColor: const Color(0xFF0A1020),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ServiceMenuScreen.stroke),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _teal, width: 1.6),
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ServiceMenuScreen.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ServiceMenuScreen.stroke),
      ),
      child: child,
    );
  }

  Widget _rideTypeChip(_WooliberRideType type) {
    final selected = _rideType == type;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() {
          _rideType = type;
          _estimateHtg = null;
        }),
        child: Container(
          height: 82,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selected
                ? _teal.withValues(alpha: 0.16)
                : const Color(0xFF0A1020),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? _teal : ServiceMenuScreen.stroke,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                type.icon,
                color: selected ? _teal : ServiceMenuScreen.muted,
              ),
              const SizedBox(height: 6),
              Text(
                type.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected
                      ? ServiceMenuScreen.ink
                      : ServiceMenuScreen.muted,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estimate = _estimateHtg;

    return Scaffold(
      backgroundColor: ServiceMenuScreen.bg,
      appBar: AppBar(
        backgroundColor: ServiceMenuScreen.bg,
        title: const Text(
          'Wooliber',
          style: TextStyle(color: _teal, fontWeight: FontWeight.w900),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            _panel(
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 24,
                    backgroundColor: Color(0x2214B8A6),
                    child: Icon(Icons.local_taxi_rounded, color: _teal),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Courses en Haiti',
                          style: TextStyle(
                            color: ServiceMenuScreen.ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.agentName.isEmpty
                              ? widget.resellerId
                              : widget.agentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ServiceMenuScreen.muted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _panel(
              child: Column(
                children: [
                  TextField(
                    controller: _pickupController,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration(
                      label: 'Depart',
                      icon: Icons.my_location_rounded,
                      hint: 'Delmas, Petion-Ville, Cap-Haitien...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _destinationController,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration(
                      label: 'Destination',
                      icon: Icons.place_rounded,
                      hint: 'Adresse ou point de repere',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    decoration: _inputDecoration(
                      label: 'Telephone client',
                      icon: Icons.phone_rounded,
                      hint: '509XXXXXXXX',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Type de course',
                    style: TextStyle(
                      color: ServiceMenuScreen.ink,
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _rideTypeChip(_WooliberRideType.moto),
                      const SizedBox(width: 8),
                      _rideTypeChip(_WooliberRideType.compact),
                      const SizedBox(width: 8),
                      _rideTypeChip(_WooliberRideType.comfort),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(Icons.route_rounded, color: _teal, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '${_distanceKm.toStringAsFixed(1)} km',
                        style: const TextStyle(
                          color: ServiceMenuScreen.ink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _distanceKm,
                    min: 1,
                    max: 30,
                    divisions: 29,
                    activeColor: _teal,
                    inactiveColor: ServiceMenuScreen.stroke,
                    label: '${_distanceKm.toStringAsFixed(1)} km',
                    onChanged: (value) => setState(() {
                      _distanceKm = value;
                      _estimateHtg = null;
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _panel(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Estimation',
                          style: TextStyle(
                            color: ServiceMenuScreen.muted,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          estimate == null ? '-- HTG' : _money(estimate),
                          style: const TextStyle(
                            color: _teal,
                            fontWeight: FontWeight.w900,
                            fontSize: 28,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filled(
                    onPressed: _estimateRide,
                    icon: const Icon(Icons.calculate_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: _teal,
                      foregroundColor: Colors.white,
                    ),
                    tooltip: 'Estimer',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _requestRide,
              icon: const Icon(Icons.near_me_rounded),
              label: const Text('Demander Wooliber'),
              style: FilledButton.styleFrom(
                backgroundColor: _teal,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                textStyle: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
