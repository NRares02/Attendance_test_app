import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const AttendanceApp());
}

/// --- Simple in‑memory domain models ---
class ClassSession {
  final String id;
  final String title;
  final DateTime scheduledAt;
  final String teacherName;
  bool started;

  /// enrollment approvals: studentId -> approved?
  final Map<String, bool> enrollmentApprovals;

  /// attendance (studentIds who attended)
  final Set<String> attendance;

  ClassSession({
    required this.id,
    required this.title,
    required this.scheduledAt,
    required this.teacherName,
    this.started = false,
    Map<String, bool>? enrollmentApprovals,
    Set<String>? attendance,
  })  : enrollmentApprovals = enrollmentApprovals ?? <String, bool>{},
        attendance = attendance ?? <String>{};
}

class UserIdentity {
  final String id; // just the name lowercased in this demo
  final String displayName;
  final UserRole role;
  UserIdentity(this.id, this.displayName, this.role);
}

enum UserRole { teacher, student }

/// --- App State (in‑memory, ChangeNotifier) ---
class AppState extends ChangeNotifier {
  UserIdentity? currentUser;
  final List<ClassSession> _classes = [];

  List<ClassSession> get classes => List.unmodifiable(_classes);

  void login(String name, UserRole role) {
    final id = name.trim().toLowerCase();
    currentUser = UserIdentity(id, name.trim(), role);
    notifyListeners();
  }

  void logout() {
    currentUser = null;
    notifyListeners();
  }

  void addClass({required String title, required DateTime when}) {
    final teacher = currentUser!;
    final cls = ClassSession(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      scheduledAt: when,
      teacherName: teacher.displayName,
    );
    _classes.add(cls);
    notifyListeners();
  }

  void startClass(String classId) {
    final c = _classes.firstWhere((e) => e.id == classId);
    c.started = true;
    notifyListeners();
  }

  /// Student requests enrollment (one time per class)
  void requestEnroll(String classId) {
    final s = currentUser!;
    final c = _classes.firstWhere((e) => e.id == classId);
    c.enrollmentApprovals.putIfAbsent(s.id, () => false);
    notifyListeners();
  }

  /// Teacher confirms a student's enrollment
  void approveEnrollment(String classId, String studentId) {
    final c = _classes.firstWhere((e) => e.id == classId);
    if (c.enrollmentApprovals.containsKey(studentId)) {
      c.enrollmentApprovals[studentId] = true;
      notifyListeners();
    }
  }

  /// Student can attend once; only if class started and at scheduled time window
  String? attend(String classId) {
    final s = currentUser!;
    final c = _classes.firstWhere((e) => e.id == classId);

    if (c.attendance.contains(s.id)) {
      return 'Ai marcat deja prezența pentru această clasă.';
    }
    if (c.enrollmentApprovals[s.id] != true) {
      return 'Înscrierea ta nu este confirmată încă.';
    }
    if (!c.started) {
      return 'Profesorul nu a pornit încă ora.';
    }
    // Time window: ±30 minute față de ora programată
    final now = DateTime.now();
    final diffMinutes = now.difference(c.scheduledAt).inMinutes.abs();
    if (diffMinutes > 30) {
      return 'Prezența se poate marca doar în fereastra de 30 minute față de ora programată.';
    }
    c.attendance.add(s.id);
    notifyListeners();
    return null; // success
  }
}

/// --- App Widget Tree ---
class AttendanceApp extends StatelessWidget {
  const AttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Simple Attendance',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: ChangeNotifierProvider(
        state: AppState(),
        child: const RootRouter(),
      ),
    );
  }
}

/// Minimal provider to avoid external packages
class ChangeNotifierProvider extends InheritedWidget {
  final AppState state;
  const ChangeNotifierProvider({
    super.key,
    required this.state,
    required super.child,
  }) : super();

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChangeNotifierProvider>()!.state;

  @override
  bool updateShouldNotify(ChangeNotifierProvider oldWidget) => state != oldWidget.state;
}

class RootRouter extends StatefulWidget {
  const RootRouter({super.key});
  @override
  State<RootRouter> createState() => _RootRouterState();
}

class _RootRouterState extends State<RootRouter> {
  AppState? _state;

  void _onStateChanged() {
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final newState = ChangeNotifierProvider.of(context);

    // Dacă se schimbă referința, dezabonăm vechiul listener și adăugăm noulul
    if (_state != newState) {
      _state?.removeListener(_onStateChanged);
      _state = newState;
      _state!.addListener(_onStateChanged);
    }
  }

  @override
  void dispose() {
    _state?.removeListener(_onStateChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);

    if (state.currentUser == null) {
      return const LoginScreen();
    }

    switch (state.currentUser!.role) {
      case UserRole.teacher:
        return const TeacherHome();
      case UserRole.student:
        return const StudentHome();
    }
  }
}


class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  UserRole _role = UserRole.teacher;

  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Autentificare simplă')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Nume'),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<UserRole>(
                    segments: const [
                      ButtonSegment(value: UserRole.teacher, label: Text('Profesor')),
                      ButtonSegment(value: UserRole.student, label: Text('Student')),
                    ],
                    selected: {_role},
                    onSelectionChanged: (s) => setState(() => _role = s.first),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      if (_name.text.trim().isEmpty) return;
                      state.login(_name.text, _role);
                    },
                    child: const Text('Intră în aplicație'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TeacherHome extends StatefulWidget {
  const TeacherHome({super.key});
  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);
    final user = state.currentUser!;
    return Scaffold(
      appBar: AppBar(
        title: Text('Profesor: ${user.displayName}'),
        actions: [
          IconButton(onPressed: state.logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.class_), label: Text('Clase')),
              NavigationRailDestination(icon: Icon(Icons.add), label: Text('Adaugă')),
            ],
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: _tab == 0 ? const _TeacherClasses() : const _AddClassForm()),
        ],
      ),
    );
  }
}

class _TeacherClasses extends StatelessWidget {
  const _TeacherClasses();

  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);
    final classes = state.classes;
    if (classes.isEmpty) {
      return const Center(child: Text('Nicio clasă încă. Adaugă una din tabul "Adaugă".'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: classes.length,
      itemBuilder: (context, i) {
        final c = classes[i];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text('Profesor: ${c.teacherName}'),
                Text('Programare: ${DateFormat('dd.MM.yyyy HH:mm').format(c.scheduledAt)}'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  FilledButton.tonal(
                    onPressed: c.started ? null : () => state.startClass(c.id),
                    child: Text(c.started ? 'Ora pornită' : 'Pornește ora'),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _showEnrollmentsDialog(context, c),
                    child: const Text('Confirmă înscrieri'),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _showReportDialog(context, c),
                    child: const Text('Raport prezență'),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEnrollmentsDialog(BuildContext context, ClassSession c) {
    final state = ChangeNotifierProvider.of(context);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Înscrieri'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c.enrollmentApprovals.isEmpty)
                const Text('Nicio cerere de înscriere încă.'),
              ...c.enrollmentApprovals.entries.map((e) => ListTile(
                title: Text(e.key),
                subtitle: Text(e.value ? 'Aprobat' : 'În așteptare'),
                trailing: e.value
                    ? const Icon(Icons.check, color: Colors.green)
                    : FilledButton(
                  onPressed: () {
                    state.approveEnrollment(c.id, e.key);
                  },
                  child: const Text('Aprobă'),
                ),
              )),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportDialog(BuildContext context, ClassSession c) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Raport prezență'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total înscriși aprobați: ' +
                  c.enrollmentApprovals.values.where((v) => v).length.toString()),
              Text('Au fost prezenți: ${c.attendance.length}'),
              const SizedBox(height: 8),
              const Text('Lista prezenți:'),
              ...c.attendance.map((s) => ListTile(leading: const Icon(Icons.person), title: Text(s))),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddClassForm extends StatefulWidget {
  const _AddClassForm();
  @override
  State<_AddClassForm> createState() => _AddClassFormState();
}

class _AddClassFormState extends State<_AddClassForm> {
  final _title = TextEditingController();
  DateTime? _when;

  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: _title, decoration: const InputDecoration(labelText: 'Titlu clasă')),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(_when == null
                  ? 'Alege data & ora'
                  : DateFormat('dd.MM.yyyy HH:mm').format(_when!)),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () async {
                  final now = DateTime.now();
                  final date = await showDatePicker(
                    context: context,
                    firstDate: now.subtract(const Duration(days: 1)),
                    lastDate: now.add(const Duration(days: 365)),
                    initialDate: now,
                  );
                  if (date == null) return;
                  final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                  if (time == null) return;
                  setState(() {
                    _when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
                  });
                },
                child: const Text('Selectează'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              if (_title.text.trim().isEmpty || _when == null) return;
              state.addClass(title: _title.text.trim(), when: _when!);
              _title.clear();
              setState(() => _when = null);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Clasă adăugată')));
            },
            child: const Text('Adaugă clasa'),
          ),
        ],
      ),
    );
  }
}

class StudentHome extends StatelessWidget {
  const StudentHome({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);
    final user = state.currentUser!;
    return Scaffold(
      appBar: AppBar(
        title: Text('Student: ${user.displayName}'),
        actions: [IconButton(onPressed: state.logout, icon: const Icon(Icons.logout))],
      ),
      body: const _StudentClassesView(),
    );
  }
}

class _StudentClassesView extends StatelessWidget {
  const _StudentClassesView();
  @override
  Widget build(BuildContext context) {
    final state = ChangeNotifierProvider.of(context);
    final user = state.currentUser!;
    final classes = state.classes;
    if (classes.isEmpty) {
      return const Center(child: Text('Nu există clase. Revino mai târziu.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: classes.length,
      itemBuilder: (context, i) {
        final c = classes[i];
        final approved = c.enrollmentApprovals[user.id] == true;
        final requested = c.enrollmentApprovals.containsKey(user.id);
        final attended = c.attendance.contains(user.id);

        final withinWindow = DateTime.now().difference(c.scheduledAt).inMinutes.abs() <= 30;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title, style: Theme.of(context).textTheme.titleLarge),
                Text('Profesor: ${c.teacherName}'),
                Text('Programare: ${DateFormat('dd.MM.yyyy HH:mm').format(c.scheduledAt)}'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  if (!requested)
                    FilledButton(
                      onPressed: () => state.requestEnroll(c.id),
                      child: const Text('Înscrie‑mă'),
                    )
                  else
                    Chip(label: Text(approved ? 'Înscriere aprobată' : 'Înscriere în așteptare')),

                  FilledButton.tonal(
                    onPressed: (!approved || attended || !c.started || !withinWindow)
                        ? null
                        : () {
                      final err = state.attend(c.id);
                      if (err != null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      } else {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(const SnackBar(content: Text('Prezență înregistrată ✅')));
                      }
                    },
                    child: Text(attended ? 'Ai fost prezent' : 'Marchează prezența'),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}
