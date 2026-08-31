part of 'app_modules.dart';

class KanbizzMember {
  final int id;
  final String name;
  final String phone;
  final int payoutPosition;
  final String status;

  const KanbizzMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.payoutPosition,
    required this.status,
  });

  factory KanbizzMember.fromJson(Map<String, dynamic> json) => KanbizzMember(
    id: _kanbizzInt(json['id']),
    name: (json['name'] ?? json['memberName'] ?? '').toString(),
    phone: (json['phone'] ?? '').toString(),
    payoutPosition: _kanbizzInt(json['payoutPosition']),
    status: (json['status'] ?? 'ACTIVE').toString(),
  );
}

class KanbizzGroup {
  final String groupCode;
  final String name;
  final double contributionAmountHTG;
  final String frequency;
  final int currentCycle;
  final int payoutPosition;
  final int paidMemberCount;
  final double collectedHTG;
  final String status;
  final List<KanbizzMember> members;

  const KanbizzGroup({
    required this.groupCode,
    required this.name,
    required this.contributionAmountHTG,
    required this.frequency,
    required this.currentCycle,
    required this.payoutPosition,
    required this.paidMemberCount,
    required this.collectedHTG,
    required this.status,
    required this.members,
  });

  KanbizzMember? get beneficiary {
    for (final member in members) {
      if (member.payoutPosition == payoutPosition) return member;
    }
    return null;
  }

  factory KanbizzGroup.fromJson(Map<String, dynamic> json) {
    final members = <KanbizzMember>[];
    final rawMembers = json['members'];
    if (rawMembers is List) {
      for (final raw in rawMembers) {
        if (raw is Map) {
          members.add(
            KanbizzMember.fromJson(
              raw.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        }
      }
    }
    return KanbizzGroup(
      groupCode: (json['groupCode'] ?? json['group_code'] ?? '').toString(),
      name: (json['name'] ?? json['groupName'] ?? '').toString(),
      contributionAmountHTG: _kanbizzDouble(
        json['contributionAmountHTG'] ?? json['contribution_amount_htg'],
      ),
      frequency: (json['frequency'] ?? 'weekly').toString(),
      currentCycle: _kanbizzInt(json['currentCycle'] ?? 1),
      payoutPosition: _kanbizzInt(json['payoutPosition'] ?? 1),
      paidMemberCount: _kanbizzInt(json['paidMemberCount']),
      collectedHTG: _kanbizzDouble(json['collectedHTG']),
      status: (json['status'] ?? 'ACTIVE').toString(),
      members: members,
    );
  }
}

class KanbizzContribution {
  final String txRef;
  final String receiptNo;
  final String groupCode;
  final String memberName;
  final int cycleNumber;
  final double amountHTG;
  final DateTime? createdAt;

  const KanbizzContribution({
    required this.txRef,
    required this.receiptNo,
    required this.groupCode,
    required this.memberName,
    required this.cycleNumber,
    required this.amountHTG,
    required this.createdAt,
  });

  factory KanbizzContribution.fromJson(Map<String, dynamic> json) =>
      KanbizzContribution(
        txRef: (json['txRef'] ?? '').toString(),
        receiptNo: (json['receiptNo'] ?? '').toString(),
        groupCode: (json['groupCode'] ?? '').toString(),
        memberName: (json['memberName'] ?? '').toString(),
        cycleNumber: _kanbizzInt(json['cycleNumber']),
        amountHTG: _kanbizzDouble(json['amountHTG']),
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
      );
}

class KanbizzSnapshot {
  final List<KanbizzGroup> groups;
  final List<KanbizzContribution> contributions;

  const KanbizzSnapshot({required this.groups, required this.contributions});

  static const empty = KanbizzSnapshot(groups: [], contributions: []);

  factory KanbizzSnapshot.fromJson(Map<String, dynamic> json) {
    final groups = <KanbizzGroup>[];
    final contributions = <KanbizzContribution>[];
    if (json['groups'] is List) {
      for (final raw in json['groups'] as List) {
        if (raw is Map) {
          groups.add(
            KanbizzGroup.fromJson(
              raw.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        }
      }
    }
    if (json['contributions'] is List) {
      for (final raw in json['contributions'] as List) {
        if (raw is Map) {
          contributions.add(
            KanbizzContribution.fromJson(
              raw.map((key, value) => MapEntry(key.toString(), value)),
            ),
          );
        }
      }
    }
    return KanbizzSnapshot(groups: groups, contributions: contributions);
  }
}

abstract interface class KanbizzGateway {
  Future<KanbizzSnapshot> load();
  Future<void> createGroup({
    required String name,
    required double contributionAmountHTG,
    required String frequency,
    required List<Map<String, String>> members,
  });
  Future<bool> recordContribution({
    required String groupCode,
    required int memberId,
    required double amountHTG,
    String note,
  });
}

class RemoteKanbizzGateway implements KanbizzGateway {
  final String resellerId;
  final String agentName;
  final String sessionToken;
  static const _base = SezaBackendConfig.apiBase;
  static const _timeout = Duration(seconds: 20);

  const RemoteKanbizzGateway({
    required this.resellerId,
    required this.agentName,
    required this.sessionToken,
  });

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$_base$path').replace(queryParameters: query);

  Future<Map<String, dynamic>> _decode(http.Response response) async {
    Map<String, dynamic> payload = <String, dynamic>{};
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        payload = decoded.map((key, value) => MapEntry(key.toString(), value));
      }
    } catch (_) {}
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return payload;
    }
    throw Exception(
      (payload['error'] ?? 'Service Kanbizz indisponible.').toString(),
    );
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async => _decode(
    await http
        .post(
          _uri(path),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $sessionToken',
          },
          body: jsonEncode({
            ...body,
            'resellerId': resellerId,
            'agentName': agentName,
          }),
        )
        .timeout(_timeout),
  );

  @override
  Future<KanbizzSnapshot> load() async {
    final response = await http
        .get(
          _uri('/api/reseller/kanbizz/snapshot', {
            'resellerId': resellerId,
            'agentName': agentName,
            'limit': '300',
          }),
          headers: {'Authorization': 'Bearer $sessionToken'},
        )
        .timeout(_timeout);
    return KanbizzSnapshot.fromJson(await _decode(response));
  }

  @override
  Future<void> createGroup({
    required String name,
    required double contributionAmountHTG,
    required String frequency,
    required List<Map<String, String>> members,
  }) async {
    await _post('/api/reseller/kanbizz/groups', {
      'groupName': name,
      'contributionAmountHTG': contributionAmountHTG,
      'frequency': frequency,
      'members': members,
    });
  }

  @override
  Future<bool> recordContribution({
    required String groupCode,
    required int memberId,
    required double amountHTG,
    String note = '',
  }) async {
    final result = await _post('/api/reseller/kanbizz/contributions', {
      'groupCode': groupCode,
      'memberId': memberId,
      'amountHTG': amountHTG,
      if (note.trim().isNotEmpty) 'note': note.trim(),
    });
    return result['cycleCompleted'] == true;
  }
}

enum KanbizzExperience { kanbizz, solDijital }

class KanbizzScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;
  final String sessionToken;
  final KanbizzGateway? gateway;
  final KanbizzExperience experience;

  const KanbizzScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
    this.sessionToken = '',
    this.gateway,
    this.experience = KanbizzExperience.kanbizz,
  });

  @override
  State<KanbizzScreen> createState() => _KanbizzScreenState();
}

class _KanbizzScreenState extends State<KanbizzScreen> {
  late final KanbizzGateway _gateway;
  KanbizzSnapshot _snapshot = KanbizzSnapshot.empty;
  bool _loading = true;
  String? _error;

  bool get _isSolDijital => widget.experience == KanbizzExperience.solDijital;
  String get _serviceTitle => _isSolDijital ? 'Sol Dijital' : 'Kanbizz';
  String get _serviceDescription => _isSolDijital
      ? 'Collectez les cotisations du sol, suivez chaque cycle et préparez la remise au bénéficiaire avec une piste SezaPay vérifiable.'
      : 'Créez et gérez vos groupes kanbizz, les membres, les contributions fixes et l’ordre de remise.';

  @override
  void initState() {
    super.initState();
    _gateway =
        widget.gateway ??
        RemoteKanbizzGateway(
          resellerId: widget.resellerId,
          agentName: widget.agentName,
          sessionToken: widget.sessionToken,
        );
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (mounted) setState(() => _loading = true);
    try {
      final snapshot = await _gateway.load();
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createGroup() async {
    final result = await showDialog<_KanbizzGroupDraft>(
      context: context,
      builder: (_) => const _KanbizzGroupDialog(),
    );
    if (result == null) return;
    setState(() => _loading = true);
    try {
      await _gateway.createGroup(
        name: result.name,
        contributionAmountHTG: result.amount,
        frequency: result.frequency,
        members: result.members,
      );
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _record(KanbizzGroup group) async {
    final draft = await showDialog<_KanbizzContributionDraft>(
      context: context,
      builder: (_) => _KanbizzContributionDialog(group: group),
    );
    if (draft == null) return;
    setState(() => _loading = true);
    try {
      final completed = await _gateway.recordContribution(
        groupCode: group.groupCode,
        memberId: draft.memberId,
        amountHTG: group.contributionAmountHTG,
        note: draft.note,
      );
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            completed
                ? 'Cycle terminé. Le prochain bénéficiaire est prêt.'
                : 'Contribution enregistrée.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _frequency(String value) => switch (value) {
    'biweekly' => 'Toutes les 2 semaines',
    'monthly' => 'Mensuel',
    _ => 'Hebdomadaire',
  };

  Widget _groupCard(KanbizzGroup group) {
    final beneficiary = group.beneficiary;
    return Card(
      color: const Color(0xFF0B1220),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFF4F46E5),
                  child: Icon(Icons.groups_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        '${group.groupCode} • ${_frequency(group.frequency)}',
                        style: const TextStyle(color: Color(0xFF94A3B8)),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${group.contributionAmountHTG.toStringAsFixed(0)} HTG',
                  style: const TextStyle(
                    color: Color(0xFF86EFAC),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: group.members.isEmpty
                  ? 0
                  : group.paidMemberCount / group.members.length,
              backgroundColor: const Color(0xFF1E293B),
              color: const Color(0xFF4F46E5),
            ),
            const SizedBox(height: 8),
            Text(
              'Cycle ${group.currentCycle} • ${group.paidMemberCount}/${group.members.length} contributions • Bénéficiaire: ${beneficiary?.name ?? '—'}',
              style: const TextStyle(color: Color(0xFFCBD5E1)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: ValueKey('kanbizz-record-${group.groupCode}'),
                onPressed: _loading ? null : () => _record(group),
                icon: const Icon(Icons.payments_rounded),
                label: const Text('Enregistrer une contribution'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020617),
      appBar: AppBar(
        backgroundColor: const Color(0xFF020617),
        foregroundColor: Colors.white,
        title: Text(_serviceTitle),
        actions: [
          IconButton(
            key: const Key('kanbizz-refresh'),
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('kanbizz-create-group'),
        onPressed: _loading ? null : _createGroup,
        icon: const Icon(Icons.group_add_rounded),
        label: const Text('Nouveau groupe'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF312E81), Color(0xFF4F46E5)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _serviceTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 24,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _serviceDescription,
                    style: const TextStyle(
                      color: Color(0xFFE0E7FF),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (_loading) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Card(
                color: const Color(0xFF3F1D2E),
                child: ListTile(
                  leading: const Icon(Icons.error_outline, color: Colors.white),
                  title: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: const Text(
                    'Aucune contribution hors ligne n’est autorisée.',
                    style: TextStyle(color: Color(0xFFFBCFE8)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Groupes actifs',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            if (!_loading && _snapshot.groups.isEmpty)
              const Card(
                color: Color(0xFF0B1220),
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Aucun groupe. Créez un groupe, ajoutez au moins deux membres et définissez l’ordre de remise.',
                    style: TextStyle(color: Color(0xFFCBD5E1)),
                  ),
                ),
              )
            else
              ..._snapshot.groups.map(_groupCard),
            if (_snapshot.contributions.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text(
                'Dernières contributions',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              ..._snapshot.contributions
                  .take(10)
                  .map(
                    (entry) => ListTile(
                      textColor: Colors.white,
                      iconColor: const Color(0xFF86EFAC),
                      leading: const Icon(Icons.verified_rounded),
                      title: Text(
                        '${entry.memberName} • ${entry.amountHTG.toStringAsFixed(0)} HTG',
                      ),
                      subtitle: Text(
                        '${entry.groupCode} • Cycle ${entry.cycleNumber} • ${entry.receiptNo}',
                        style: const TextStyle(color: Color(0xFF94A3B8)),
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KanbizzGroupDraft {
  final String name;
  final double amount;
  final String frequency;
  final List<Map<String, String>> members;
  const _KanbizzGroupDraft(
    this.name,
    this.amount,
    this.frequency,
    this.members,
  );
}

class _KanbizzGroupDialog extends StatefulWidget {
  const _KanbizzGroupDialog();
  @override
  State<_KanbizzGroupDialog> createState() => _KanbizzGroupDialogState();
}

class _KanbizzGroupDialogState extends State<_KanbizzGroupDialog> {
  final _name = TextEditingController();
  final _amount = TextEditingController();
  final _members = TextEditingController();
  String _frequency = 'weekly';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _members.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = double.tryParse(_amount.text.trim());
    final members = _members.text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .map((line) {
          final parts = line.split('|');
          return {
            'name': parts.first.trim(),
            if (parts.length > 1) 'phone': parts[1].trim(),
          };
        })
        .toList(growable: false);
    if (_name.text.trim().length < 2 ||
        amount == null ||
        amount <= 0 ||
        members.length < 2) {
      setState(
        () => _error = 'Nom, montant positif et au moins 2 membres requis.',
      );
      return;
    }
    Navigator.pop(
      context,
      _KanbizzGroupDraft(_name.text.trim(), amount, _frequency, members),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nouveau groupe Kanbizz'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nom du groupe'),
          ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Contribution fixe (HTG)',
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _frequency,
            decoration: const InputDecoration(labelText: 'Fréquence'),
            items: const [
              DropdownMenuItem(value: 'weekly', child: Text('Hebdomadaire')),
              DropdownMenuItem(
                value: 'biweekly',
                child: Text('Toutes les 2 semaines'),
              ),
              DropdownMenuItem(value: 'monthly', child: Text('Mensuel')),
            ],
            onChanged: (value) =>
                setState(() => _frequency = value ?? 'weekly'),
          ),
          TextField(
            controller: _members,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Membres dans l’ordre de remise',
              hintText: 'Marie | 509...\nJean | 509...',
            ),
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        key: const Key('kanbizz-save-group'),
        onPressed: _submit,
        child: const Text('Créer'),
      ),
    ],
  );
}

class _KanbizzContributionDraft {
  final int memberId;
  final String note;
  const _KanbizzContributionDraft(this.memberId, this.note);
}

class _KanbizzContributionDialog extends StatefulWidget {
  final KanbizzGroup group;
  const _KanbizzContributionDialog({required this.group});
  @override
  State<_KanbizzContributionDialog> createState() =>
      _KanbizzContributionDialogState();
}

class _KanbizzContributionDialogState
    extends State<_KanbizzContributionDialog> {
  int? _memberId;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Contribution • ${widget.group.name}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Membre', style: Theme.of(context).textTheme.labelLarge),
        ),
        const SizedBox(height: 8),
        Wrap(
          key: const Key('kanbizz-member-field'),
          spacing: 8,
          runSpacing: 8,
          children: widget.group.members
              .map(
                (member) => ChoiceChip(
                  key: Key('kanbizz-member-${member.id}'),
                  label: Text('${member.payoutPosition}. ${member.name}'),
                  selected: _memberId == member.id,
                  onSelected: (_) => setState(() => _memberId = member.id),
                ),
              )
              .toList(growable: false),
        ),
        const SizedBox(height: 10),
        Text(
          '${widget.group.contributionAmountHTG.toStringAsFixed(2)} HTG • Cycle ${widget.group.currentCycle}',
        ),
        TextField(
          controller: _note,
          decoration: const InputDecoration(labelText: 'Note (optionnel)'),
        ),
        const SizedBox(height: 8),
        const Text(
          'Confirmez uniquement après réception réelle des fonds.',
          style: TextStyle(fontSize: 12),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        key: const Key('kanbizz-confirm-contribution'),
        onPressed: _memberId == null
            ? null
            : () => Navigator.pop(
                context,
                _KanbizzContributionDraft(_memberId!, _note.text),
              ),
        child: const Text('Confirmer'),
      ),
    ],
  );
}

int _kanbizzInt(dynamic value) =>
    value is num ? value.toInt() : int.tryParse((value ?? '').toString()) ?? 0;
double _kanbizzDouble(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse((value ?? '').toString()) ?? 0;
