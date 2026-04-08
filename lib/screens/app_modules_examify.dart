part of 'app_modules.dart';

enum _ExamifyScanTarget { rubric, studentAnswer }

class ExamifyScreen extends StatefulWidget {
  final String resellerId;
  final String agentName;

  const ExamifyScreen({
    super.key,
    required this.resellerId,
    required this.agentName,
  });

  @override
  State<ExamifyScreen> createState() => _ExamifyScreenState();
}

class _ExamifyScreenState extends State<ExamifyScreen> {
  static const Color accent = Color(0xFF38BDF8);
  static const Color bg = Color(0xFF020617);
  static const Color card = Color(0xFF0B1220);
  static const Color stroke = Color(0xFF1E293B);
  static const Color ink = Color(0xFFE5E7EB);
  static const Color muted = Color(0xFF94A3B8);

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _questionController = TextEditingController();
  final TextEditingController _rubricController = TextEditingController();
  final TextEditingController _studentController = TextEditingController();
  final TextEditingController _maxScoreController = TextEditingController(
    text: '20',
  );
  final ImagePicker _imagePicker = ImagePicker();

  _ExamifyAnalysis? _analysis;
  Uint8List? _scanPreviewBytes;
  String? _scanFileName;
  String? _scanStatus;
  _ExamifyScanTarget? _lastImportedScanTarget;
  _ExamifyScanTarget? _activeScanTarget;
  bool _isImportingScan = false;

  bool get _ocrSupportedOnDevice =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    unawaited(_recoverLostScan());
  }

  @override
  void dispose() {
    _titleController.dispose();
    _questionController.dispose();
    _rubricController.dispose();
    _studentController.dispose();
    _maxScoreController.dispose();
    super.dispose();
  }

  Future<void> _recoverLostScan() async {
    if (!_ocrSupportedOnDevice) return;

    try {
      final response = await _imagePicker.retrieveLostData();
      if (response.isEmpty) return;
      final file = response.files != null && response.files!.isNotEmpty
          ? response.files!.first
          : null;
      if (file == null) return;
      await _importScan(
        file,
        target: _activeScanTarget ?? _ExamifyScanTarget.studentAnswer,
        recovered: true,
      );
    } catch (_) {
      // Ignore recovery failures and keep the main flow usable.
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _loadDemo() {
    _titleController.text = 'Controle d histoire';
    _questionController.text =
        'Expliquez deux causes de la Revolution haitienne et decrivez un impact majeur.';
    _rubricController.text = [
      'Mentionne au moins deux causes comme l esclavage, l inegalite coloniale ou l instabilite politique francaise.',
      'Explique comment ces causes ont conduit a la revolte au lieu de seulement les lister.',
      'Decrit un impact concret comme l independance d Haiti, l abolition ou l influence mondiale.',
      'Utilise au moins un detail precis, un exemple, une annee ou un personnage nomme.',
    ].join('\n');
    _studentController.text =
        'La Revolution haitienne est nee de l esclavage et des profondes inegalites a Saint-Domingue. Les personnes reduites en esclavage et les libres de couleur vivaient dans des conditions tres dures, tandis que les idees de la Revolution francaise fragilisaient aussi l ancien ordre. Ces tensions ont pousse a la revolte parce que la population voyait a la fois l injustice et une occasion de changement. Un impact majeur a ete l independance en 1804, qui a cree la premiere republique noire et remis en cause l esclavage dans le monde atlantique.';
    _maxScoreController.text = '20';
    _runAnalysis();
  }

  void _clearAll() {
    _titleController.clear();
    _questionController.clear();
    _rubricController.clear();
    _studentController.clear();
    _maxScoreController.text = '20';
    setState(() {
      _analysis = null;
      _scanPreviewBytes = null;
      _scanFileName = null;
      _scanStatus = null;
      _lastImportedScanTarget = null;
      _activeScanTarget = null;
    });
  }

  void _copyReport() {
    final analysis = _analysis;
    if (analysis == null) {
      _showSnack('Lancez Examify d abord.');
      return;
    }
    final report = analysis.toReport(
      examTitle: _titleController.text.trim(),
      question: _questionController.text.trim(),
    );
    Clipboard.setData(ClipboardData(text: report));
    _showSnack('Rapport Examify copie.');
  }

  void _runAnalysis() {
    final rubric = _rubricController.text.trim();
    final student = _studentController.text.trim();
    if (rubric.isEmpty || student.isEmpty) {
      _showSnack(
        'Ajoutez d abord les points du bareme et la reponse de l eleve.',
      );
      return;
    }

    final maxScore =
        double.tryParse(_maxScoreController.text.trim().replaceAll(',', '.')) ??
        20;

    final analysis = _ExamifyAnalyzer.analyze(
      question: _questionController.text.trim(),
      rubric: rubric,
      studentAnswer: student,
      maxScore: maxScore <= 0 ? 20 : maxScore,
    );

    setState(() => _analysis = analysis);
  }

  TextEditingController _controllerForTarget(_ExamifyScanTarget target) {
    switch (target) {
      case _ExamifyScanTarget.rubric:
        return _rubricController;
      case _ExamifyScanTarget.studentAnswer:
        return _studentController;
    }
  }

  String _targetLabel(_ExamifyScanTarget target) {
    switch (target) {
      case _ExamifyScanTarget.rubric:
        return 'Bareme ou corrige';
      case _ExamifyScanTarget.studentAnswer:
        return 'Reponse de l eleve';
    }
  }

  String _cameraLabel(_ExamifyScanTarget target) {
    switch (target) {
      case _ExamifyScanTarget.rubric:
        return 'Prendre une photo du bareme';
      case _ExamifyScanTarget.studentAnswer:
        return 'Prendre une photo de la copie';
    }
  }

  Future<void> _openScanSheet(_ExamifyScanTarget target) async {
    if (!_ocrSupportedOnDevice) {
      _showSnack(
        'Le scan OCR est disponible uniquement sur Android et iPhone.',
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _ExamifyScreenState.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        Widget option({
          required IconData icon,
          required String label,
          required Future<void> Function() onTap,
        }) {
          return ListTile(
            leading: Icon(icon, color: _ExamifyScreenState.accent),
            title: Text(
              label,
              style: const TextStyle(
                color: _ExamifyScreenState.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            onTap: () async {
              Navigator.pop(sheetContext);
              await onTap();
            },
          );
        }

        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(
                icon: Icons.photo_camera_rounded,
                label: _cameraLabel(target),
                onTap: () => _pickScan(ImageSource.camera, target),
              ),
              option(
                icon: Icons.photo_library_rounded,
                label: 'Choisir depuis la galerie',
                onTap: () => _pickScan(ImageSource.gallery, target),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickScan(ImageSource source, _ExamifyScanTarget target) async {
    if (_isImportingScan) return;
    _activeScanTarget = target;
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        imageQuality: 92,
      );
      if (file == null) {
        _activeScanTarget = null;
        return;
      }
      await _importScan(file, target: target);
    } catch (_) {
      _activeScanTarget = null;
      _showSnack('Impossible d ouvrir le selecteur d images.');
    }
  }

  Future<void> _importScan(
    XFile file, {
    required _ExamifyScanTarget target,
    bool recovered = false,
  }) async {
    if (!_ocrSupportedOnDevice) {
      _showSnack(
        'Le scan OCR est disponible uniquement sur Android et iPhone.',
      );
      return;
    }

    setState(() {
      _isImportingScan = true;
      _scanStatus = 'Lecture du scan avec OCR...';
    });

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final previewBytes = await file.readAsBytes();
      final image = InputImage.fromFilePath(file.path);
      final recognizedText = await recognizer.processImage(image);
      final extracted = _cleanRecognizedText(recognizedText.text);
      final controller = _controllerForTarget(target);
      final existingText = controller.text.trim();

      setState(() {
        _scanPreviewBytes = previewBytes;
        _scanFileName = _fileLabel(file);
        _analysis = null;
        _lastImportedScanTarget = target;
      });

      if (extracted.isEmpty) {
        setState(() {
          _scanStatus = 'Scan importe, mais aucun texte n a ete detecte.';
        });
        _showSnack('Aucun texte detecte dans l image selectionnee.');
        return;
      }

      controller.text = existingText.isEmpty || existingText == extracted
          ? extracted
          : '$existingText\n\n$extracted';

      setState(() {
        _scanStatus = recovered
            ? 'Le scan recupere a ete importe dans ${_targetLabel(target)}.'
            : 'Le scan a ete importe dans ${_targetLabel(target)}.';
      });
      _showSnack(
        recovered
            ? 'Scan recupere importe dans ${_targetLabel(target)}.'
            : 'Scan OCR importe dans ${_targetLabel(target)}.',
      );
    } catch (_) {
      setState(() {
        _scanStatus =
            'L OCR a echoue sur cette image. Essayez une photo plus nette.';
      });
      _showSnack(
        'Echec de l OCR. Essayez une photo plus nette avec un meilleur eclairage.',
      );
    } finally {
      await recognizer.close();
      if (mounted) {
        setState(() {
          _isImportingScan = false;
          _activeScanTarget = null;
        });
      }
    }
  }

  String _fileLabel(XFile file) {
    final normalized = file.path.replaceAll('\\', '/');
    final label = normalized
        .split('/')
        .where((part) => part.isNotEmpty)
        .lastOrNull;
    return label == null || label.isEmpty ? 'scan-examen.jpg' : label;
  }

  String _cleanRecognizedText(String source) {
    return source
        .replaceAll('\r\n', '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        title: const Text(
          'Examify',
          style: TextStyle(color: accent, fontWeight: FontWeight.w900),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Text(
                widget.agentName.isEmpty ? widget.resellerId : widget.agentName,
                style: const TextStyle(
                  color: muted,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: accent.withValues(alpha: 0.45)),
                gradient: const LinearGradient(
                  colors: [Color(0xFF082F49), Color(0xFF0F172A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Assistant de correction',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Corrigez des copies, faites ressortir les points manquants du bareme et signalez les schemas suspects d ecriture IA.',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Examify ne prouve pas l utilisation de l IA. Il met en avant des signaux pour aider l enseignant a verifier la copie plus attentivement.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _ExamifySectionCard(
              title: 'Configuration de l examen',
              subtitle:
                  'La question est facultative. Le bareme fonctionne mieux quand chaque point attendu est ecrit sur sa propre ligne.',
              child: Column(
                children: [
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Examen ou matiere',
                      hintText: 'Exemple : Examen final de biologie',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _questionController,
                    minLines: 2,
                    maxLines: 4,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Consigne ou question',
                      hintText:
                          'Exemple : Expliquez le processus de photosynthese.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _maxScoreController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: const TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Note maximale',
                            hintText: '20',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF08111F),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: stroke),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bonne pratique',
                                style: TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Utilisez des lignes de bareme courtes pour faire correspondre clairement les idees attendues.',
                                style: TextStyle(
                                  color: muted,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _ExamifySectionCard(
              title: 'Bareme et reponse de l eleve',
              subtitle:
                  'Entrez les points attendus, puis collez la reponse de l eleve.',
              child: Column(
                children: [
                  TextField(
                    controller: _rubricController,
                    minLines: 5,
                    maxLines: 8,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Bareme ou corrige',
                      hintText:
                          'Un point attendu par ligne.\nExemple :\nDefinit la photosynthese.\nCite la lumiere, l eau et le dioxyde de carbone.\nExplique la production de glucose et d oxygene.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _studentController,
                    minLines: 7,
                    maxLines: 12,
                    style: const TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Reponse de l eleve',
                      hintText: 'Collez la reponse de l eleve ici.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: _runAnalysis,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: const Text(
                    'Lancer Examify',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _isImportingScan
                      ? null
                      : () => _openScanSheet(_ExamifyScanTarget.studentAnswer),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: const BorderSide(color: stroke),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  icon:
                      _isImportingScan &&
                          _activeScanTarget == _ExamifyScanTarget.studentAnswer
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.document_scanner_rounded),
                  label: Text(
                    _isImportingScan &&
                            _activeScanTarget ==
                                _ExamifyScanTarget.studentAnswer
                        ? 'Scan en cours...'
                        : 'Importer la copie',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _isImportingScan
                      ? null
                      : () => _openScanSheet(_ExamifyScanTarget.rubric),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: const BorderSide(color: stroke),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  icon:
                      _isImportingScan &&
                          _activeScanTarget == _ExamifyScanTarget.rubric
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.fact_check_rounded),
                  label: Text(
                    _isImportingScan &&
                            _activeScanTarget == _ExamifyScanTarget.rubric
                        ? 'Scan en cours...'
                        : 'Importer le bareme',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _loadDemo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: const BorderSide(color: stroke),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.science_rounded),
                  label: const Text(
                    'Charger un exemple',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _copyReport,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: const BorderSide(color: stroke),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  icon: const Icon(Icons.copy_all_rounded),
                  label: const Text(
                    'Copier le rapport',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton.icon(
                  onPressed: _clearAll,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Effacer'),
                ),
              ],
            ),
            if (_scanPreviewBytes != null || _scanStatus != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF08111F),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: stroke),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: stroke),
                      ),
                      child: _scanPreviewBytes == null
                          ? const Icon(
                              Icons.document_scanner_rounded,
                              color: accent,
                            )
                          : ClipRRect(
                              borderRadius: BorderRadius.circular(11),
                              child: Image.memory(
                                _scanPreviewBytes!,
                                fit: BoxFit.cover,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Scan importe',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                          if (_scanFileName != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              _scanFileName!,
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          if (_lastImportedScanTarget != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Destination : ${_targetLabel(_lastImportedScanTarget!)}',
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (_scanStatus != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _scanStatus!,
                              style: const TextStyle(
                                color: muted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ],
                          if (!_ocrSupportedOnDevice) ...[
                            const SizedBox(height: 6),
                            const Text(
                              'L import OCR fonctionne sur Android et iPhone.',
                              style: TextStyle(
                                color: muted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (analysis != null) ...[
              const SizedBox(height: 16),
              _ExamifySummaryCard(analysis: analysis),
              const SizedBox(height: 12),
              _ExamifySectionCard(
                title: 'Correction enseignant',
                subtitle:
                    'Utilisez ceci comme premiere revue avant d attribuer la note finale.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ExamifyBulletGroup(
                      title: 'Commentaires',
                      items: analysis.feedback,
                    ),
                    const SizedBox(height: 12),
                    _ExamifyBulletGroup(
                      title: 'Points forts reperes',
                      items: analysis.strengths,
                    ),
                    const SizedBox(height: 12),
                    _ExamifyBulletGroup(
                      title: 'Points manquants ou faibles',
                      items: analysis.missingConcepts,
                      emptyText:
                          'Aucun manque majeur dans le bareme n a ete detecte.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _ExamifySectionCard(
                title: 'Revue du risque d ecriture IA',
                subtitle:
                    'Signaux de depistage uniquement. Ne l utilisez pas seul comme preuve de faute.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: analysis.aiReview.color.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: analysis.aiReview.color.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                          child: Text(
                            analysis.aiReview.label,
                            style: TextStyle(
                              color: analysis.aiReview.color,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                              letterSpacing: 0.35,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            analysis.aiReview.summary,
                            style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 10,
                        value: analysis.aiReview.score / 100,
                        backgroundColor: const Color(0xFF0F172A),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          analysis.aiReview.color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Score de risque : ${analysis.aiReview.score.toStringAsFixed(0)} / 100',
                      style: const TextStyle(
                        color: muted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ExamifyBulletGroup(
                      title: 'Signaux',
                      items: analysis.aiReview.signals,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExamifySummaryCard extends StatelessWidget {
  final _ExamifyAnalysis analysis;

  const _ExamifySummaryCard({required this.analysis});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ExamifyScreenState.stroke),
        color: _ExamifyScreenState.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Resultat Examify',
                      style: TextStyle(
                        color: _ExamifyScreenState.accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      analysis.performanceLabel,
                      style: const TextStyle(
                        color: _ExamifyScreenState.ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _ExamifyScreenState.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _ExamifyScreenState.accent.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      analysis.scoreLabel,
                      style: const TextStyle(
                        color: _ExamifyScreenState.ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Note suggeree',
                      style: TextStyle(
                        color: _ExamifyScreenState.muted,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ExamifyMetricChip(
                label: 'Couverture du bareme',
                value: '${analysis.coveragePercent.toStringAsFixed(0)}%',
              ),
              _ExamifyMetricChip(
                label: 'Points couverts',
                value: '${analysis.matchedCriteria}/${analysis.totalCriteria}',
              ),
              _ExamifyMetricChip(
                label: 'Nombre de mots',
                value: analysis.wordCount.toString(),
              ),
              _ExamifyMetricChip(
                label: 'Phrases',
                value: analysis.sentenceCount.toString(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExamifyMetricChip extends StatelessWidget {
  final String label;
  final String value;

  const _ExamifyMetricChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF08111F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _ExamifyScreenState.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: _ExamifyScreenState.ink,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: _ExamifyScreenState.muted,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamifySectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _ExamifySectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _ExamifyScreenState.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _ExamifyScreenState.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _ExamifyScreenState.ink,
              fontWeight: FontWeight.w900,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: _ExamifyScreenState.muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ExamifyBulletGroup extends StatelessWidget {
  final String title;
  final List<String> items;
  final String emptyText;

  const _ExamifyBulletGroup({
    required this.title,
    required this.items,
    this.emptyText = 'Rien a afficher.',
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _ExamifyScreenState.accent,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text(
            emptyText,
            style: const TextStyle(
              color: _ExamifyScreenState.muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          )
        else
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(
                      Icons.circle,
                      size: 7,
                      color: _ExamifyScreenState.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        color: _ExamifyScreenState.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ExamifyAnalysis {
  final double score;
  final double maxScore;
  final double coveragePercent;
  final int matchedCriteria;
  final int totalCriteria;
  final int wordCount;
  final int sentenceCount;
  final List<String> feedback;
  final List<String> strengths;
  final List<String> missingConcepts;
  final _ExamifyAiReview aiReview;

  const _ExamifyAnalysis({
    required this.score,
    required this.maxScore,
    required this.coveragePercent,
    required this.matchedCriteria,
    required this.totalCriteria,
    required this.wordCount,
    required this.sentenceCount,
    required this.feedback,
    required this.strengths,
    required this.missingConcepts,
    required this.aiReview,
  });

  String get scoreLabel =>
      '${score % 1 == 0 ? score.toStringAsFixed(0) : score.toStringAsFixed(1)} / ${maxScore % 1 == 0 ? maxScore.toStringAsFixed(0) : maxScore.toStringAsFixed(1)}';

  String get performanceLabel {
    if (coveragePercent >= 85) return 'Bonne maitrise du bareme';
    if (coveragePercent >= 60) {
      return 'Maitrise partielle avec des details manquants';
    }
    return 'Necessite une revue enseignant et un suivi';
  }

  String toReport({required String examTitle, required String question}) {
    final buffer = StringBuffer()
      ..writeln('Rapport Examify')
      ..writeln(
        'Examen : ${examTitle.isEmpty ? 'Examen sans titre' : examTitle}',
      );
    if (question.isNotEmpty) {
      buffer.writeln('Question : $question');
    }
    buffer
      ..writeln('Note suggeree : $scoreLabel')
      ..writeln('Couverture du bareme : ${coveragePercent.toStringAsFixed(0)}%')
      ..writeln('Points couverts : $matchedCriteria / $totalCriteria')
      ..writeln('Nombre de mots : $wordCount')
      ..writeln('Nombre de phrases : $sentenceCount')
      ..writeln('Risque d ecriture IA : ${aiReview.label}')
      ..writeln('')
      ..writeln('Commentaires :');
    for (final item in feedback) {
      buffer.writeln('- $item');
    }
    if (strengths.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Points forts :');
      for (final item in strengths) {
        buffer.writeln('- $item');
      }
    }
    if (missingConcepts.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('Points manquants :');
      for (final item in missingConcepts) {
        buffer.writeln('- $item');
      }
    }
    buffer
      ..writeln('')
      ..writeln('Signaux IA :');
    for (final item in aiReview.signals) {
      buffer.writeln('- $item');
    }
    return buffer.toString().trim();
  }
}

class _ExamifyAiReview {
  final double score;
  final String label;
  final Color color;
  final String summary;
  final List<String> signals;

  const _ExamifyAiReview({
    required this.score,
    required this.label,
    required this.color,
    required this.summary,
    required this.signals,
  });
}

class _ExamifyCriterion {
  final String text;
  final List<String> keywords;

  const _ExamifyCriterion({required this.text, required this.keywords});
}

class _ExamifyCriterionMatch {
  final _ExamifyCriterion criterion;
  final bool matched;
  final double coverage;

  const _ExamifyCriterionMatch({
    required this.criterion,
    required this.matched,
    required this.coverage,
  });
}

class _ExamifyAnalyzer {
  static const Set<String> _stopWords = <String>{
    'a',
    'an',
    'and',
    'are',
    'as',
    'at',
    'be',
    'by',
    'de',
    'des',
    'du',
    'en',
    'et',
    'for',
    'from',
    'how',
    'il',
    'in',
    'into',
    'is',
    'la',
    'le',
    'les',
    'of',
    'on',
    'or',
    'par',
    'pour',
    'that',
    'the',
    'their',
    'this',
    'to',
    'une',
    'with',
  };

  static const List<String> _formulaicPhrases = <String>[
    'as an ai',
    'language model',
    'chatgpt',
    'in conclusion',
    'overall',
    'moreover',
    'furthermore',
    'it is important to note',
    'in today s world',
    'this essay will',
    'delve into',
    'multifaceted',
    'landscape',
    'crucial',
    'foster',
    'leverage',
    'en conclusion',
    'dans le monde actuel',
    'il est important de noter',
    'par ailleurs',
  ];

  static _ExamifyAnalysis analyze({
    required String question,
    required String rubric,
    required String studentAnswer,
    required double maxScore,
  }) {
    final criteria = _parseCriteria(rubric);
    final normalizedStudent = _normalizeText(studentAnswer);
    final studentTokens = _tokenize(studentAnswer);
    final studentTokenSet = studentTokens.toSet();
    final studentSentences = _splitSentences(studentAnswer);

    final matches = criteria
        .map(
          (criterion) => _matchCriterion(
            criterion,
            normalizedStudent: normalizedStudent,
            studentTokenSet: studentTokenSet,
          ),
        )
        .toList();

    final matchedCriteria = matches.where((match) => match.matched).toList();
    final coveragePercent = matches.isEmpty
        ? 0.0
        : (matchedCriteria.length / matches.length) * 100;
    final score = ((coveragePercent / 100) * maxScore).clamp(0, maxScore);

    final strengths = matchedCriteria
        .map((match) => 'Couvre : ${match.criterion.text}')
        .take(3)
        .toList();
    final missingConcepts = matches
        .where((match) => !match.matched)
        .map((match) => 'Manque ou faible : ${match.criterion.text}')
        .take(4)
        .toList();

    final feedback = <String>[
      if (coveragePercent >= 85)
        'La reponse couvre la plupart des points attendus du bareme.'
      else if (coveragePercent >= 60)
        'La reponse couvre l idee principale mais manque certains points attendus.'
      else
        'La reponse ne couvre pas plusieurs attentes du bareme et demande une verification manuelle.',
      if (studentTokens.length < 35)
        'La reponse est courte. Demandez a l eleve de developper davantage.'
      else if (_hasEvidenceMarkers(studentAnswer))
        'La reponse contient au moins un detail concret ou un exemple.'
      else
        'Demandez un exemple concret, une date, une citation ou un fait nomme pour renforcer la reponse.',
      if (studentSentences.length <= 1 && studentTokens.length > 45)
        'La reponse serait plus claire si elle etait decoupee en phrases plus courtes.',
      if (matchedCriteria.isNotEmpty && missingConcepts.isNotEmpty)
        'L eleve montre une comprehension partielle mais devrait traiter les concepts manquants avant d obtenir tout le credit.',
    ];

    final aiReview = _buildAiReview(
      question: question,
      rubric: rubric,
      studentAnswer: studentAnswer,
      normalizedStudent: normalizedStudent,
      studentTokens: studentTokens,
      studentSentences: studentSentences,
      coveragePercent: coveragePercent,
    );

    return _ExamifyAnalysis(
      score: double.parse(score.toStringAsFixed(1)),
      maxScore: maxScore,
      coveragePercent: coveragePercent,
      matchedCriteria: matchedCriteria.length,
      totalCriteria: matches.length,
      wordCount: studentTokens.length,
      sentenceCount: math.max(1, studentSentences.length),
      feedback: feedback,
      strengths: strengths,
      missingConcepts: missingConcepts,
      aiReview: aiReview,
    );
  }

  static _ExamifyCriterionMatch _matchCriterion(
    _ExamifyCriterion criterion, {
    required String normalizedStudent,
    required Set<String> studentTokenSet,
  }) {
    final overlap = criterion.keywords
        .where(studentTokenSet.contains)
        .toList(growable: false);
    final coverage = criterion.keywords.isEmpty
        ? 0.0
        : overlap.length / criterion.keywords.length;
    final phraseHit = _hasPhraseHit(
      keywords: criterion.keywords,
      normalizedStudent: normalizedStudent,
    );
    final matched =
        phraseHit ||
        coverage >= 0.55 ||
        (overlap.length >= 2 && coverage >= 0.34) ||
        (criterion.keywords.length == 1 && overlap.isNotEmpty);

    return _ExamifyCriterionMatch(
      criterion: criterion,
      matched: matched,
      coverage: coverage,
    );
  }

  static _ExamifyAiReview _buildAiReview({
    required String question,
    required String rubric,
    required String studentAnswer,
    required String normalizedStudent,
    required List<String> studentTokens,
    required List<String> studentSentences,
    required double coveragePercent,
  }) {
    var risk = 12.0;
    final signals = <String>[];

    final phraseHits = _formulaicPhrases
        .where(normalizedStudent.contains)
        .toList(growable: false);
    final explicitAiReference = phraseHits.any(
      (phrase) =>
          phrase == 'as an ai' ||
          phrase == 'language model' ||
          phrase == 'chatgpt',
    );

    if (explicitAiReference) {
      risk += 65;
      signals.add(
        'La reponse fait explicitement reference a une generation IA ou a un modele de langage.',
      );
    }

    final genericHits = phraseHits
        .where(
          (phrase) =>
              phrase != 'as an ai' &&
              phrase != 'language model' &&
              phrase != 'chatgpt',
        )
        .toList(growable: false);
    if (genericHits.isNotEmpty) {
      risk += math.min(24, genericHits.length * 7).toDouble();
      signals.add(
        'Formulations convenues detectees : ${genericHits.take(3).join(', ')}.',
      );
    }

    if (studentSentences.length >= 3) {
      final lengths = studentSentences
          .map((sentence) => _tokenize(sentence).length.toDouble())
          .where((value) => value > 0)
          .toList();
      if (lengths.length >= 3) {
        final average =
            lengths.reduce((sum, value) => sum + value) / lengths.length;
        final variance =
            lengths
                .map((value) => math.pow(value - average, 2).toDouble())
                .reduce((sum, value) => sum + value) /
            lengths.length;
        final deviation = math.sqrt(variance);
        if (average >= 14 && deviation <= 4.5) {
          risk += 14;
          signals.add('Les longueurs de phrase sont anormalement uniformes.');
        }
      }
    }

    final repeatedOpeners = _repeatedOpeners(studentSentences);
    if (repeatedOpeners.isNotEmpty) {
      risk += 8;
      signals.add(
        'Plusieurs phrases commencent par le meme schema : ${repeatedOpeners.join(', ')}.',
      );
    }

    final alignmentTerms = _keywordsFromText('$question $rubric');
    if (alignmentTerms.isNotEmpty) {
      final overlap =
          alignmentTerms.where(studentTokens.toSet().contains).length /
          alignmentTerms.length;
      if (studentTokens.length > 80 && overlap < 0.18) {
        risk += 9;
        signals.add(
          'La reponse reutilise peu le vocabulaire direct de la consigne ou du bareme.',
        );
      }
    }

    if (studentTokens.length > 120 && coveragePercent < 50) {
      risk += 12;
      signals.add(
        'La reponse est fluide et longue mais reste peu alignee sur le bareme.',
      );
    }

    if (!_hasEvidenceMarkers(studentAnswer) && studentTokens.length > 70) {
      risk += 6;
      signals.add(
        'La reponse reste generale et contient peu de details concrets.',
      );
    } else if (_hasEvidenceMarkers(studentAnswer)) {
      risk -= 8;
    }

    risk = risk.clamp(5, 95);

    late final String label;
    late final Color color;
    late final String summary;

    if (risk >= 65) {
      label = 'RISQUE ELEVE';
      color = const Color(0xFFEF4444);
      summary =
          'Plusieurs signaux paraissent rediges par machine. Verifiez les brouillons, les sources et faites un suivi oral avant de decider.';
    } else if (risk >= 35) {
      label = 'RISQUE MOYEN';
      color = const Color(0xFFF59E0B);
      summary =
          'Certains schemas d ecriture meritent une revue manuelle, mais le resultat n est pas concluant.';
    } else {
      label = 'RISQUE FAIBLE';
      color = const Color(0xFF22C55E);
      summary =
          'Aucun schema fort d ecriture automatisee ne ressort de cette reponse seule.';
    }

    if (signals.isEmpty) {
      signals.add(
        'Aucun marqueur fort d ecriture IA n a ete detecte a partir de la formulation et de la structure seules.',
      );
    }

    return _ExamifyAiReview(
      score: double.parse(risk.toStringAsFixed(0)),
      label: label,
      color: color,
      summary: summary,
      signals: signals,
    );
  }

  static List<_ExamifyCriterion> _parseCriteria(String rubric) {
    final rawLines = rubric
        .split(RegExp(r'[\r\n]+'))
        .map(_cleanCriterionText)
        .where((line) => line.isNotEmpty)
        .toList();

    final segments = rawLines.length <= 1
        ? rawLines
              .expand(
                (line) => line
                    .split(RegExp(r'(?<=[.;])\s+'))
                    .map(_cleanCriterionText)
                    .where((segment) => segment.isNotEmpty),
              )
              .toList()
        : rawLines;

    final criteria = segments
        .map((segment) {
          final keywords = _keywordsFromText(segment).take(6).toList();
          return _ExamifyCriterion(text: segment, keywords: keywords);
        })
        .where((criterion) => criterion.text.isNotEmpty)
        .toList();

    if (criteria.isNotEmpty) return criteria;

    final fallback = _cleanCriterionText(rubric);
    if (fallback.isEmpty) return const <_ExamifyCriterion>[];
    return <_ExamifyCriterion>[
      _ExamifyCriterion(
        text: fallback,
        keywords: _keywordsFromText(fallback).take(6).toList(),
      ),
    ];
  }

  static String _cleanCriterionText(String input) {
    return input
        .trim()
        .replaceFirst(RegExp(r'^[-*0-9.)\s]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static List<String> _splitSentences(String source) {
    return source
        .split(RegExp(r'[.!?]+'))
        .map((sentence) => sentence.trim())
        .where((sentence) => sentence.isNotEmpty)
        .toList();
  }

  static List<String> _keywordsFromText(String source) {
    return _tokenize(source)
        .where((token) => token.length > 2 && !_stopWords.contains(token))
        .toList();
  }

  static List<String> _tokenize(String source) {
    return RegExp(r'[a-z0-9]+')
        .allMatches(_normalizeText(source))
        .map((match) => match.group(0)!)
        .toList();
  }

  static String _normalizeText(String source) {
    return source
        .toLowerCase()
        .replaceAll(RegExp(r'[àáâãäå]'), 'a')
        .replaceAll(RegExp(r'[ç]'), 'c')
        .replaceAll(RegExp(r'[èéêë]'), 'e')
        .replaceAll(RegExp(r'[ìíîï]'), 'i')
        .replaceAll(RegExp(r'[ñ]'), 'n')
        .replaceAll(RegExp(r'[òóôõö]'), 'o')
        .replaceAll(RegExp(r'[ùúûü]'), 'u')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool _hasPhraseHit({
    required List<String> keywords,
    required String normalizedStudent,
  }) {
    if (keywords.length < 2) return false;
    for (var index = 0; index < keywords.length - 1; index++) {
      final phrase = '${keywords[index]} ${keywords[index + 1]}';
      if (phrase.length >= 8 && normalizedStudent.contains(phrase)) {
        return true;
      }
    }
    return false;
  }

  static bool _hasEvidenceMarkers(String source) {
    final normalized = _normalizeText(source);
    return RegExp(r'\b(17|18|19|20)\d{2}\b').hasMatch(source) ||
        RegExp(r'\d').hasMatch(source) ||
        normalized.contains('for example') ||
        normalized.contains('for instance') ||
        normalized.contains('such as') ||
        normalized.contains('par exemple') ||
        normalized.contains('parce que') ||
        normalized.contains('because');
  }

  static List<String> _repeatedOpeners(List<String> sentences) {
    final counts = <String, int>{};
    for (final sentence in sentences) {
      final tokens = _tokenize(sentence);
      if (tokens.length < 2) continue;
      final opener = '${tokens[0]} ${tokens[1]}';
      counts.update(opener, (value) => value + 1, ifAbsent: () => 1);
    }
    return counts.entries
        .where((entry) => entry.value >= 2)
        .map((entry) => entry.key)
        .take(2)
        .toList();
  }
}
