import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../../data/datasources/api_client.dart';
import '../../data/models/dashboard_models.dart';
import '../../data/models/profile_photo_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/dashboard_repository.dart';
import '../../data/services/push_service.dart';
import '../../core/utils/nationality_flag.dart';
import 'auth/login_screen.dart';
import 'tactics/tactic_detail_screen.dart';
import 'tactics/tactic_editor_screen.dart';
import 'player/add_medical_report_screen.dart';
import 'player/medical_report_detail_screen.dart';
import 'profile/add_profile_photo_screen.dart';
import 'profile/profile_details_screen.dart';
import '../widgets/nationality_badge.dart';
import 'event_detail_screen.dart';
import 'event_editor_screen.dart';
import 'league_table_screen.dart';

class DashboardScreen extends StatefulWidget {
  final String userRole;

  const DashboardScreen({super.key, required this.userRole});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final DashboardRepository _dashboardRepository = DashboardRepository();
  final AuthRepository _authRepository = AuthRepository();
  List<EventModel> _events = [];
  List<TeamMemberModel> _teamMembers = [];
  List<TacticModel> _tactics = [];
  List<MedicalReportModel> _medicalReports = [];
  // Raporty medyczne trenera są pobierane dopiero po biometrii (T-14).
  bool _medicalUnlocked = false;
  UserModel? _currentUser;
  File? _profilePhoto;
  Uint8List? _profilePhotoBytes;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDashboardData();
    PushService.instance.register(
      _dashboardRepository,
      onForegroundMessage: (text) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Po przejściu aplikacji w tło wymagamy ponownej biometrii i czyścimy dane zdrowotne z pamięci.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused || !_medicalUnlocked) return;
    setState(() {
      _medicalUnlocked = false;
      _medicalReports = [];
      if (_selectedIndex == 2) _selectedIndex = 0;
    });
  }

  Future<void> _signOut(Future<void> Function() logout) async {
    await PushService.instance.unregister(_dashboardRepository);
    try {
      await logout();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Wylogowano lokalnie, ale serwer zwrócił błąd: ${error.message}',
          ),
          backgroundColor: Colors.orange[800],
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Future<void> _unlockMedicalReports() async {
    final messenger = ScaffoldMessenger.of(context);
    final auth = LocalAuthentication();
    bool ok;
    try {
      ok = await auth.isDeviceSupported() &&
          await auth.authenticate(
            localizedReason: 'Potwierdź tożsamość, aby zobaczyć raporty medyczne',
            persistAcrossBackgrounding: true,
          );
    } on LocalAuthException {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Dostęp do raportów wymaga biometrii lub blokady ekranu.'),
      ));
      return;
    }
    try {
      final reports = await _dashboardRepository.fetchMedicalReports();
      if (!mounted) return;
      setState(() {
        _medicalReports = reports;
        _medicalUnlocked = true;
        _selectedIndex = 2;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _loadDashboardData() async {
    try {
      final requests = <Future<dynamic>>[
        _dashboardRepository.fetchEvents(),
        _dashboardRepository.fetchTeamMembers(),
        _dashboardRepository.fetchTactics(),
      ];
      final currentUserIndex = requests.length;
      requests.add(_authRepository.fetchCurrentUser());
      final results = await Future.wait(requests);
      ProfilePhotoModel? profilePhoto;
      try {
        profilePhoto = await _dashboardRepository.fetchProfilePhoto();
      } on ApiException {
        profilePhoto = null;
      }
      if (!mounted) return;
      setState(() {
        _events = results[0] as List<EventModel>;
        _teamMembers = results[1] as List<TeamMemberModel>;
        _tactics = results[2] as List<TacticModel>;
        _currentUser = results[currentUserIndex] as UserModel;
        _profilePhotoBytes = profilePhoto?.bytes;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.message;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Serwer zwrócił nieprawidłowe dane.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isCoach = widget.userRole == 'Trener';

    // Lista widoków zmieniających się po kliknięciu w menu na dole
    final List<Widget> pages = [
      // Zakładka 1: Strona główna / Wydarzenia
      _buildHomeScreen(isCoach),

      // Zakładka 2: Taktyka i Składy
      _buildTacticsScreen(isCoach),

      // Zakładka 3: Kadra / Raporty
      _buildTeamScreen(isCoach),

      // Zakładka 4: Profil / Ustawienia
      _buildProfileScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text('Szatnia Manager (${widget.userRole})'),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.leaderboard),
            tooltip: 'Tabela ligowa',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => LeagueTableScreen(
                  isCoach: isCoach,
                  repository: _dashboardRepository,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Wyloguj',
            onPressed: () => _signOut(_authRepository.logout),
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: Colors.green[800],
        unselectedItemColor: Colors.grey[600],
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          if (index == 2 && isCoach && !_medicalUnlocked) {
            _unlockMedicalReports();
            return;
          }
          setState(() {
            _selectedIndex = index;
          });
        },
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'Terminarz',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.sports),
            label: 'Taktyka',
          ),
          BottomNavigationBarItem(
            icon: Icon(isCoach ? Icons.medical_services : Icons.group),
            label: isCoach ? 'Raporty' : 'Drużyna',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }

  // WIDOK 1: Terminarz i Wydarzenia
  Widget _buildHomeScreen(bool isCoach) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_loadError!, textAlign: TextAlign.center),
        ),
      );
    }
    final nextEvent = _events.isEmpty ? null : _events.first;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            Card(
              color: Colors.green[50],
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Najbliższe wydarzenie',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      nextEvent == null
                          ? 'Brak zaplanowanych wydarzeń'
                          : '${nextEvent.title} (${_formatEventDate(nextEvent.startsAt)})',
                    ),
                    const SizedBox(height: 12),
                    if (!isCoach)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                        ),
                        onPressed: nextEvent == null
                            ? null
                            : () => _showPresenceDialog(context, nextEvent.id),
                        icon: const Icon(Icons.check, color: Colors.white),
                        label: const Text(
                          'Zgłoś obecność / absencję',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Wszystkie wydarzenia',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 8),
            if (_events.isEmpty)
              const Text('Brak zaplanowanych wydarzeń.')
            else
              ..._events.map(
                (event) => Card(
                  child: ListTile(
                    leading: Icon(
                      event.type == 'match'
                          ? Icons.sports_soccer
                          : Icons.fitness_center,
                      color: Colors.green[700],
                    ),
                    title: Text(event.title),
                    subtitle: Text(
                      '${_formatEventDate(event.startsAt)}\n${event.location}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EventDetailScreen(event: event),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (isCoach)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              onPressed: _openEventEditor,
              icon: const Icon(Icons.add),
              label: const Text('Dodaj wydarzenie'),
            ),
          ),
      ],
    );
  }

  Future<void> _openEventEditor() async {
    final draft = await Navigator.of(context).push<EventDraft>(
      MaterialPageRoute(builder: (_) => const EventEditorScreen()),
    );
    if (!mounted || draft == null) return;
    try {
      final event = await _dashboardRepository.createEvent(
        type: draft.type,
        title: draft.title,
        startsAt: draft.startsAt,
        endsAt: draft.endsAt,
        location: draft.location,
      );
      if (!mounted) return;
      setState(
        () => _events = [..._events, event]
          ..sort((first, second) => first.startsAt.compareTo(second.startsAt)),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wydarzenie zostało zapisane.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: Colors.red),
      );
    } on FormatException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Serwer zwrócił nieprawidłowe dane.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  String _formatEventDate(DateTime value) {
    final date = value.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day.$month.${date.year}, $hour:$minute';
  }

  String _formatProfileDate(DateTime value) {
    final date = value.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day.$month.${date.year}';
  }

  String _profileValue(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? 'Nie podano' : normalized;
  }

  String _nationalityValue(String? value) {
    final normalized = value?.trim();
    if (normalized == null || normalized.isEmpty) return 'Nie podano';
    final label = countryNameForNationality(normalized) ?? normalized;
    final flag = flagEmojiForNationality(normalized);
    return flag == null ? label : '$flag $label';
  }

  String _preferredFootLabel(String? preferredFoot) => switch (preferredFoot) {
    'left' => 'Lewa',
    'right' => 'Prawa',
    'both' => 'Obie',
    _ => 'Nie podano',
  };

  // WIDOK 2: Taktyka
  Widget _buildTacticsScreen(bool isCoach) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_tactics.isEmpty) {
      return Stack(
        children: [
          Center(
            child: Text(
              isCoach
                  ? 'Brak zapisanych taktyk.'
                  : 'Trener nie opublikował jeszcze taktyki.',
            ),
          ),
          if (isCoach) _buildCreateTacticButton(),
        ],
      );
    }
    return Stack(
      children: [
        ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _tactics.length,
          itemBuilder: (context, index) {
            final tactic = _tactics[index];
            return Card(
              child: ExpansionTile(
                leading: const Icon(Icons.sports_soccer, color: Colors.green),
                title: Text(tactic.title),
                subtitle: Text(tactic.published ? 'Opublikowana' : 'Szkic'),
                trailing: IconButton(
                  tooltip: 'Otwórz taktykę',
                  icon: const Icon(Icons.open_in_new),
                  onPressed: () => _openTacticDetails(tactic),
                ),
                children: [
                  if (tactic.content.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(tactic.content),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        if (isCoach) _buildCreateTacticButton(),
      ],
    );
  }

  Future<void> _openTacticDetails(TacticModel tactic) async {
    final updated = await Navigator.of(context).push<TacticModel>(
      MaterialPageRoute(
        builder: (_) => TacticDetailScreen(
          tactic: tactic,
          players: _teamMembers,
          canDelete: widget.userRole == 'Trener',
          onDelete: () => _deleteTactic(tactic),
          onEdit: widget.userRole == 'Trener'
              ? () => _editTactic(tactic)
              : null,
        ),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() {
      final index = _tactics.indexWhere((item) => item.id == updated.id);
      if (index >= 0) _tactics[index] = updated;
    });
  }

  Future<TacticModel?> _editTactic(TacticModel tactic) async {
    final draft = await Navigator.of(context).push<TacticDraft>(
      MaterialPageRoute(
        builder: (_) =>
            TacticEditorScreen(players: _teamMembers, initialTactic: tactic),
      ),
    );
    if (!mounted || draft == null) return null;
    try {
      return await _dashboardRepository.updateSquadTactic(
        tacticId: tactic.id,
        expectedVersion: tactic.version,
        title: draft.title,
        formation: draft.formation,
        lineup: draft.lineup,
        published: draft.published,
      );
    } on ApiException catch (error) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: Colors.red),
      );
      return null;
    }
  }

  Future<void> _deleteTactic(TacticModel tactic) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Usuń taktykę?'),
        content: Text('Taktyka „${tactic.title}” zostanie usunięta.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _dashboardRepository.deleteTactic(tactic.id);
      if (!mounted) return;
      setState(() => _tactics.removeWhere((item) => item.id == tactic.id));
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Taktyka została usunięta.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildCreateTacticButton() {
    return Positioned(
      right: 16,
      bottom: 16,
      child: FloatingActionButton.extended(
        onPressed: _openTacticEditor,
        icon: const Icon(Icons.add),
        label: const Text('Nowa taktyka'),
      ),
    );
  }

  Future<void> _openTacticEditor() async {
    final draft = await Navigator.of(context).push<TacticDraft>(
      MaterialPageRoute(
        builder: (_) => TacticEditorScreen(players: _teamMembers),
      ),
    );
    if (!mounted || draft == null) return;
    await _createTactic(
      title: draft.title,
      content: 'Formacja ${draft.formation}',
      published: draft.published,
      formation: draft.formation,
      lineup: draft.lineup,
    );
  }

  Future<void> _createTactic({
    required String title,
    required String content,
    required bool published,
    String formation = '4-3-3',
    List<Map<String, dynamic>> lineup = const [],
  }) async {
    try {
      final tactic = await _dashboardRepository.createSquadTactic(
        title: title,
        formation: formation,
        lineup: lineup,
        published: published,
      );
      if (!mounted) return;
      setState(() => _tactics = [tactic, ..._tactics]);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Taktyka została zapisana.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: Colors.red),
      );
    }
  }

  // WIDOK 3: Raporty / Kadra
  Widget _buildTeamScreen(bool isCoach) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(child: Text(_loadError!));
    }
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            Text(
              isCoach ? 'Raporty Medyczne i Absencje' : 'Kadra Zespołu',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (isCoach)
              OutlinedButton.icon(
                onPressed: _createInvitation,
                icon: const Icon(Icons.person_add),
                label: const Text('Zaproś zawodnika do drużyny'),
              ),
            if (isCoach) const SizedBox(height: 8),
            if (isCoach && _medicalReports.isNotEmpty)
              ..._medicalReports.map(
                (report) => ListTile(
                  leading: NationalityBadge(
                    nationality: _teamMemberFor(report.playerId)?.nationality,
                    child: const CircleAvatar(
                      backgroundColor: Colors.transparent,
                      child: Icon(Icons.medical_services, color: Colors.red),
                    ),
                  ),
                  title: Text(report.diagnosis),
                  subtitle: Text(_playerNameFor(report.playerId)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openMedicalReport(report),
                ),
              ),
            ..._teamMembers.map(
              (member) => ListTile(
                leading: _teamMemberAvatar(member),
                title: Text(member.name),
                subtitle: Text(
                  member.availability == 'present'
                      ? 'Obecny'
                      : member.availability == 'unknown'
                      ? 'Brak danych o obecności'
                      : 'Nieobecny',
                ),
                trailing:
                    isCoach &&
                        member.availability != 'present' &&
                        member.availability != 'unknown'
                    ? const Icon(Icons.lock, color: Colors.red)
                    : null,
              ),
            ),
          ],
        ),
        if (isCoach)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              onPressed: _openMedicalReportForm,
              icon: const Icon(Icons.add),
              label: const Text('Dodaj raport'),
            ),
          ),
      ],
    );
  }

  Future<void> _createInvitation() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final invitation = await _dashboardRepository.createInvitation();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Link zaproszenia'),
          content: SelectableText(invitation.deepLink),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: invitation.deepLink),
                );
                if (!context.mounted) return;
                Navigator.of(context).pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Link zaproszenia skopiowany.')),
                );
              },
              child: const Text('Kopiuj link'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Zamknij'),
            ),
          ],
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: Colors.red),
      );
    }
  }

  TeamMemberModel? _teamMemberFor(String playerId) {
    final player = _teamMembers.where((member) => member.id == playerId);
    return player.isEmpty ? null : player.first;
  }

  String _playerNameFor(String playerId) {
    return _teamMemberFor(playerId)?.name ?? 'Nieznany zawodnik';
  }

  Widget _teamMemberAvatar(TeamMemberModel member) {
    return NationalityBadge(
      nationality: member.nationality,
      child: CircleAvatar(
        child: Text(member.name.isEmpty ? '?' : member.name.substring(0, 1)),
      ),
    );
  }

  Future<void> _openMedicalReport(MedicalReportModel report) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MedicalReportDetailScreen(
          report: report,
          playerName: _playerNameFor(report.playerId),
          onDelete: () => _dashboardRepository.deleteMedicalReport(report.id!),
        ),
      ),
    );
    if (deleted == true && mounted) {
      setState(() {
        _medicalReports.removeWhere((item) => item.id == report.id);
      });
    }
  }

  Future<void> _openMedicalReportForm() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddMedicalReportScreen()),
    );
    if (created != true || !mounted) return;
    try {
      final reports = await _dashboardRepository.fetchMedicalReports();
      if (mounted) setState(() => _medicalReports = reports);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  // WIDOK 4: Profil
  Widget _buildProfileScreen() {
    final user = _currentUser;
    final dateOfBirth = user?.dateOfBirth;
    final nationalityFlag = flagEmojiForNationality(user?.nationality);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: SizedBox(
            width: 88,
            height: 88,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 40,
                    backgroundImage: _profilePhoto == null
                        ? (_profilePhotoBytes == null
                              ? null
                              : MemoryImage(_profilePhotoBytes!))
                        : FileImage(_profilePhoto!),
                    child: _profilePhoto == null && _profilePhotoBytes == null
                        ? const Icon(Icons.person, size: 40)
                        : null,
                  ),
                ),
                if (nationalityFlag != null)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Semantics(
                      label: 'Flaga narodowości: ${user?.nationality}',
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(
                          nationalityFlag,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          user?.fullName ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(user?.email ?? '', textAlign: TextAlign.center),
        const SizedBox(height: 4),
        Text(
          'Zalogowany jako: ${widget.userRole}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        const Text(
          'Dane osobowe',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.public),
                title: const Text('Narodowość'),
                subtitle: Text(_nationalityValue(user?.nationality)),
              ),
              ListTile(
                leading: const Icon(Icons.cake_outlined),
                title: const Text('Data urodzenia'),
                subtitle: Text(
                  dateOfBirth == null
                      ? 'Nie podano'
                      : _formatProfileDate(dateOfBirth),
                ),
              ),
              if (user?.role == 'player') ...[
                ListTile(
                  leading: const Icon(Icons.sports_soccer),
                  title: const Text('Pozycja na boisku'),
                  subtitle: Text(_profileValue(user?.position)),
                ),
                ListTile(
                  leading: const Icon(Icons.directions_run),
                  title: const Text('Preferowana noga'),
                  subtitle: Text(_preferredFootLabel(user?.preferredFoot)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: () async {
            final photo = await Navigator.of(context).push<File>(
              MaterialPageRoute(builder: (_) => const AddProfilePhotoScreen()),
            );
            if (photo != null && mounted) {
              try {
                await _dashboardRepository.saveProfilePhoto(photo);
                if (!mounted) return;
                setState(() {
                  _profilePhoto = photo;
                  _profilePhotoBytes = null;
                });
              } on ApiException catch (error) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(error.message),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            }
          },
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(
            _profilePhoto == null && _profilePhotoBytes == null
                ? 'Dodaj zdjęcie profilowe'
                : 'Zmień zdjęcie profilowe',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final updatedUser = await Navigator.of(context).push<UserModel>(
              MaterialPageRoute(
                builder: (_) =>
                    ProfileDetailsScreen(isPlayer: user?.role == 'player'),
              ),
            );
            if (updatedUser != null && mounted) {
              setState(() {
                _currentUser = updatedUser;
                _teamMembers = _teamMembers.map((member) {
                  if (member.id != updatedUser.id) return member;
                  return TeamMemberModel(
                    id: member.id,
                    name: member.name,
                    availability: member.availability,
                    role: member.role,
                    nationality: updatedUser.nationality,
                  );
                }).toList();
              });
            }
          },
          icon: const Icon(Icons.badge_outlined),
          label: Text(
            user == null ? 'Uzupełnij dane osobowe' : 'Edytuj dane osobowe',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _signOut(_authRepository.logoutAll),
          icon: const Icon(Icons.devices_other),
          label: const Text('Wyloguj ze wszystkich urządzeń'),
        ),
        const SizedBox(height: 16),
        const Center(child: Text('Wersja aplikacji: 1.0.0-dev')),
      ],
    );
  }

  // Okienko zgłaszania nieobecności przez zawodnika
  void _showPresenceDialog(BuildContext context, String eventId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Zgłoś status na mecz'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.check_circle, color: Colors.green),
              title: const Text('Będę obecny'),
              onTap: () => _submitAttendance(context, eventId, 'present'),
            ),
            ListTile(
              leading: const Icon(Icons.work, color: Colors.orange),
              title: const Text('Nieobecny: Praca'),
              onTap: () => _submitAttendance(context, eventId, 'work', 'Praca'),
            ),
            ListTile(
              leading: const Icon(Icons.healing, color: Colors.red),
              title: const Text('Nieobecny: Kontuzja / Choroba'),
              onTap: () => _submitAttendance(
                context,
                eventId,
                'injury_illness',
                'Kontuzja / Choroba',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitAttendance(
    BuildContext context,
    String eventId,
    String status, [
    String? reason,
  ]) async {
    Navigator.pop(context);
    try {
      await _dashboardRepository.setAttendance(
        eventId: eventId,
        status: status,
        reason: reason,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Status obecności został zapisany.')),
      );
    } on ApiException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message), backgroundColor: Colors.red),
      );
    }
  }
}
