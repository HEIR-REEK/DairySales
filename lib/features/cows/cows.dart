import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/format.dart';
import '../../core/repository.dart';
import '../../core/widgets.dart';

const cowStatuses = [
  'lactating',
  'dry',
  'pregnant',
  'sick',
  'recovering',
  'inactive'
];
const breeds = [
  'Friesian',
  'Ayrshire',
  'Jersey',
  'Guernsey',
  'Crossbreed',
  'Other'
];
const healthTypes = [
  'vaccination',
  'deworming',
  'treatment',
  'vet_visit',
  'disease',
  'other'
];

Color statusColor(String s) => switch (s) {
      'lactating' => C.green,
      'pregnant' => C.blue,
      'dry' => C.amber,
      'sick' => C.red,
      'recovering' => C.purple,
      _ => Colors.grey,
    };

Widget cowAvatar(Rec cow, {double size = 46}) {
  final path = str(cow['photo_path']);
  final has = path.isNotEmpty && File(path).existsSync();
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
        color: C.mint,
        borderRadius: BorderRadius.circular(size / 3),
        image: has
            ? DecorationImage(image: FileImage(File(path)), fit: BoxFit.cover)
            : null),
    child:
        has ? null : Icon(Icons.pets_rounded, color: C.green, size: size * .5),
  );
}

// ======================================================================= list
class CowsPage extends StatefulWidget {
  const CowsPage({super.key});
  @override
  State<CowsPage> createState() => _CowsPageState();
}

class _CowsPageState extends State<CowsPage> {
  late Future<List<Object>> _f = _load();
  String _q = '';
  bool _archived = false;

  @override
  void initState() {
    super.initState();
    Repo.i.cowRevision.addListener(_onCowChange);
    Repo.i.milkRevision.addListener(_onCowChange);
    Repo.i.animalRevision.addListener(_onCowChange);
  }

  @override
  void dispose() {
    Repo.i.cowRevision.removeListener(_onCowChange);
    Repo.i.milkRevision.removeListener(_onCowChange);
    Repo.i.animalRevision.removeListener(_onCowChange);
    super.dispose();
  }

  void _onCowChange() {
    if (mounted) _refresh();
  }

  Future<List<Object>> _load() async {
    final t = isoDate(today());
    return [
      await Repo.i.cows(archived: _archived),
      await Repo.i.cowDayTotals(t),
      {for (final a in await Repo.i.withdrawalAlerts(t)) str(a['cow_id'])},
    ];
  }

  void _refresh() => setState(() => _f = _load());

  Future<void> _open(Widget page) async {
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => page));
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Row(children: [
            const Expanded(
                child: Text('My cows',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: C.ink))),
            FilterChip(
                label: Text(_archived ? 'Archived' : 'Active'),
                selected: _archived,
                onSelected: (v) {
                  _archived = v;
                  _refresh();
                }),
            const SizedBox(width: 8),
            IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: C.green),
                onPressed: () => _open(const CowFormPage()),
                icon: const Icon(Icons.add_rounded)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: TextField(
              decoration: dec('Search name or ID', icon: Icons.search_rounded),
              onChanged: (v) => setState(() => _q = v.toLowerCase())),
        ),
        Expanded(
          child: FutureBuilder<List<Object>>(
            future: _f,
            builder: (context, snap) {
              if (!snap.hasData)
                return const Center(child: CircularProgressIndicator());
              final all = snap.data![0] as List<Rec>;
              final totals = snap.data![1] as Map<String, double>;
              final withheld = snap.data![2] as Set<String>;
              final cows = all
                  .where((c) =>
                      '${c['name']} ${c['code']}'.toLowerCase().contains(_q))
                  .toList();
              if (all.isEmpty) {
                return EmptyState(
                    icon: Icons.pets_rounded,
                    title: _archived ? 'No archived cows' : 'No cows yet',
                    message: 'Register your first cow to start recording milk.',
                    actionLabel: _archived ? null : 'Add a cow',
                    onAction: () => _open(const CowFormPage()));
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                itemCount: cows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final c = cows[i];
                  final id = str(c['id']);
                  return Panel(
                    onTap: () => _open(CowProfilePage(cowId: id)),
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      cowAvatar(c),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(str(c['name']),
                                  style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: C.ink)),
                              Text(
                                  '${c['code']} · ${str(c['breed']).isEmpty ? 'Breed not set' : c['breed']}',
                                  style: subStyle),
                              const SizedBox(height: 5),
                              Wrap(spacing: 6, children: [
                                Pill(cap(str(c['status'])),
                                    color: statusColor(str(c['status']))),
                                if (withheld.contains(id))
                                  const Pill('Milk withheld', color: C.red),
                              ]),
                            ]),
                      ),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(litres(totals[id] ?? 0),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, color: C.ink)),
                            const Text('today', style: subStyle),
                          ]),
                    ]),
                  );
                },
              );
            },
          ),
        ),
      ]);
}

// ======================================================================= form
class CowFormPage extends StatefulWidget {
  const CowFormPage({super.key, this.cow});
  final Rec? cow;
  @override
  State<CowFormPage> createState() => _CowFormPageState();
}

class _CowFormPageState extends State<CowFormPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _code = TextEditingController(),
      _notes = TextEditingController();
  String _breed = breeds.first, _status = 'lactating';
  DateTime? _dob, _acquired;
  String? _photo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.cow;
    if (c == null) {
      Repo.i.nextCowCode().then((v) {
        if (mounted) _code.text = v;
      });
    } else {
      _name.text = str(c['name']);
      _code.text = str(c['code']);
      _notes.text = str(c['notes']);
      _breed = breeds.contains(c['breed']) ? str(c['breed']) : 'Other';
      _status = str(c['status']);
      _dob = DateTime.tryParse(str(c['date_of_birth']));
      _acquired = DateTime.tryParse(str(c['acquired_on']));
      _photo = str(c['photo_path']).isEmpty ? null : str(c['photo_path']);
    }
  }

  Future<void> _pickPhoto(ImageSource src) async {
    final x = await ImagePicker()
        .pickImage(source: src, maxWidth: 1024, imageQuality: 80);
    if (x == null) return;
    final dir = Directory(
        p.join((await getApplicationDocumentsDirectory()).path, 'cow_photos'));
    await dir.create(recursive: true);
    final saved =
        await File(x.path).copy(p.join(dir.path, '${const Uuid().v4()}.jpg'));
    if (mounted) setState(() => _photo = saved.path);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await Repo.i.saveCow({
        if (widget.cow != null) 'id': widget.cow!['id'],
        'name': _name.text.trim(),
        'code': _code.text.trim().toUpperCase(),
        'breed': _breed,
        'date_of_birth': _dob == null ? null : isoDate(_dob!),
        'acquired_on': _acquired == null ? null : isoDate(_acquired!),
        'status': _status,
        'photo_path': _photo,
        'notes': _notes.text.trim(),
      });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(
            context,
            e.toString().contains('UNIQUE')
                ? 'That cow ID is already used.'
                : 'Could not save: $e',
            error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar:
            AppBar(title: Text(widget.cow == null ? 'Add cow' : 'Edit cow')),
        body: Form(
          key: _form,
          child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Center(
                  child: GestureDetector(
                    onTap: () => showSheet<void>(
                        context,
                        (ctx) =>
                            Column(mainAxisSize: MainAxisSize.min, children: [
                              ListTile(
                                  leading:
                                      const Icon(Icons.photo_camera_rounded),
                                  title: const Text('Take photo'),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _pickPhoto(ImageSource.camera);
                                  }),
                              ListTile(
                                  leading:
                                      const Icon(Icons.photo_library_rounded),
                                  title: const Text('Choose from gallery'),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _pickPhoto(ImageSource.gallery);
                                  }),
                            ])),
                    child: Stack(children: [
                      cowAvatar({'photo_path': _photo}, size: 96),
                      Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                  color: C.green, shape: BoxShape.circle),
                              child: const Icon(Icons.edit_rounded,
                                  color: Colors.white, size: 14))),
                    ]),
                  ),
                ),
                const SizedBox(height: 22),
                TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: dec('Cow name'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter a name' : null),
                const SizedBox(height: 14),
                TextFormField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: dec('Cow ID'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter an ID' : null),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                    value: _breed,
                    decoration: dec('Breed'),
                    items: [
                      for (final b in breeds)
                        DropdownMenuItem(value: b, child: Text(b))
                    ],
                    onChanged: (v) => setState(() => _breed = v!)),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                    value: _status,
                    decoration: dec('Status'),
                    items: [
                      for (final s in cowStatuses)
                        DropdownMenuItem(value: s, child: Text(cap(s)))
                    ],
                    onChanged: (v) => setState(() => _status = v!)),
                const SizedBox(height: 14),
                DateField(
                    label: 'Date of birth',
                    value: _dob,
                    allowClear: true,
                    last: DateTime.now(),
                    onChanged: (d) => setState(() => _dob = d)),
                const SizedBox(height: 14),
                DateField(
                    label: 'Date acquired',
                    value: _acquired,
                    allowClear: true,
                    last: DateTime.now(),
                    onChanged: (d) => setState(() => _acquired = d)),
                const SizedBox(height: 14),
                TextFormField(
                    controller: _notes, maxLines: 3, decoration: dec('Notes')),
                const SizedBox(height: 24),
                FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save cow')),
              ]),
        ),
      );
}

// ===================================================================== profile
class CowProfilePage extends StatefulWidget {
  const CowProfilePage({super.key, required this.cowId});
  final String cowId;
  @override
  State<CowProfilePage> createState() => _CowProfilePageState();
}

class _CowProfilePageState extends State<CowProfilePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this)
    ..addListener(() => setState(() {}));
  late Future<List<Object?>> _f = _load();

  Future<List<Object?>> _load() async => [
        await Repo.i.cow(widget.cowId),
        await Repo.i.cowSeries(widget.cowId, 14),
        await Repo.i.cowHistory(widget.cowId),
        await Repo.i.healthFor(widget.cowId),
        await Repo.i.breedingFor(widget.cowId),
        await Repo.i.withdrawalAlerts(isoDate(today())),
      ];
  void _refresh() => setState(() => _f = _load());

  @override
  void initState() {
    super.initState();
    Repo.i.cowRevision.addListener(_refresh);
    Repo.i.milkRevision.addListener(_refresh);
    Repo.i.animalRevision.addListener(_refresh);
  }

  @override
  void dispose() {
    Repo.i.cowRevision.removeListener(_refresh);
    Repo.i.milkRevision.removeListener(_refresh);
    Repo.i.animalRevision.removeListener(_refresh);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _archiveToggle(Rec cow) async {
    final archived = cow['is_archived'] == 1;
    final ok = await confirmDialog(
        context,
        archived ? 'Restore cow?' : 'Archive cow?',
        archived
            ? 'The cow will return to your active herd.'
            : 'Archived cows are hidden from milk recording but all their records are kept.',
        ok: archived ? 'Restore' : 'Archive');
    if (!ok) return;
    await Repo.i.setArchived(widget.cowId, !archived);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Object?>>(
        future: _f,
        builder: (context, snap) {
          if (!snap.hasData)
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          final cow = snap.data![0] as Rec?;
          if (cow == null)
            return const Scaffold(body: Center(child: Text('Cow not found')));
          final series = snap.data![1] as List<Rec>;
          final history = snap.data![2] as List<Rec>;
          final health = snap.data![3] as List<Rec>;
          final breeding = snap.data![4] as List<Rec>;
          final withheld = (snap.data![5] as List<Rec>)
              .any((a) => a['cow_id'] == widget.cowId);
          final last7 =
              series.skip(7).fold<double>(0, (a, e) => a + dbl(e['litres']));
          return Scaffold(
            appBar: AppBar(
              title: Text(str(cow['name'])),
              actions: [
                IconButton(
                    icon: const Icon(Icons.edit_rounded),
                    onPressed: () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => CowFormPage(cow: cow)));
                      _refresh();
                    }),
                IconButton(
                    icon: Icon(cow['is_archived'] == 1
                        ? Icons.unarchive_rounded
                        : Icons.archive_outlined),
                    onPressed: () => _archiveToggle(cow)),
              ],
              bottom: TabBar(
                  controller: _tabs,
                  labelColor: C.green,
                  indicatorColor: C.green,
                  tabs: const [
                    Tab(text: 'Milk'),
                    Tab(text: 'Health'),
                    Tab(text: 'Breeding')
                  ]),
            ),
            floatingActionButton: _tabs.index == 0
                ? null
                : FloatingActionButton.extended(
                    backgroundColor: C.green,
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                        _tabs.index == 1 ? 'Health record' : 'Breeding record'),
                    onPressed: () async {
                      if (_tabs.index == 1) {
                        await showHealthSheet(context, cowId: widget.cowId);
                      } else {
                        await showBreedingSheet(context, widget.cowId);
                      }
                      _refresh();
                    }),
            body: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                child: Panel(
                  child: Row(children: [
                    cowAvatar(cow, size: 60),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                '${cow['code']} · ${str(cow['breed']).isEmpty ? '—' : cow['breed']}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, color: C.ink)),
                            if (str(cow['date_of_birth']).isNotEmpty)
                              Text(
                                  'Born ${prettyDate(str(cow['date_of_birth']))}',
                                  style: subStyle),
                            const SizedBox(height: 6),
                            Wrap(spacing: 6, children: [
                              Pill(cap(str(cow['status'])),
                                  color: statusColor(str(cow['status']))),
                              if (withheld)
                                const Pill('Milk withheld', color: C.red),
                              if (cow['is_archived'] == 1)
                                const Pill('Archived', color: Colors.grey),
                            ]),
                          ]),
                    ),
                  ]),
                ),
              ),
              Expanded(
                child: TabBarView(controller: _tabs, children: [
                  // Milk
                  ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      children: [
                        Row(children: [
                          Expanded(
                              child: StatCard(
                                  icon: Icons.water_drop_rounded,
                                  label: 'Last 7 days',
                                  value: litres(last7),
                                  foot: '${litres(last7 / 7)} / day')),
                          const SizedBox(width: 11),
                          Expanded(
                              child: StatCard(
                                  icon: Icons.today_rounded,
                                  label: 'Today',
                                  value: litres(dbl(series.last['litres'])),
                                  tint: const Color(0xFFFFF1DE),
                                  color: C.amber)),
                        ]),
                        const Heading('Last 14 days'),
                        Panel(child: ProductionBars(series: series)),
                        const Heading('History'),
                        if (history.isEmpty)
                          const Panel(
                              child: Text('No milk recorded for this cow yet.',
                                  style: subStyle)),
                        for (final h in history)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Panel(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 11),
                              child: Row(children: [
                                Expanded(
                                    child: Text(prettyDate(str(h['d'])),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: C.ink))),
                                for (final s in sessions)
                                  Padding(
                                      padding: const EdgeInsets.only(right: 10),
                                      child: Text(
                                          h[s] == null
                                              ? '–'
                                              : dbl(h[s]).toStringAsFixed(1),
                                          style: subStyle)),
                                SizedBox(
                                    width: 62,
                                    child: Text(litres(dbl(h['total'])),
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            color: C.green))),
                              ]),
                            ),
                          ),
                        if (history.isNotEmpty)
                          const Padding(
                              padding: EdgeInsets.only(top: 4),
                              child: Text(
                                  'Columns: morning · afternoon · evening · total',
                                  style: subStyle)),
                      ]),
                  // Health
                  _recordList(health, 'No health records yet.', (h) {
                    final w = str(h['withdrawal_until']);
                    return _RecordTile(
                        title: cap(str(h['event_type'])),
                        date: prettyDate(str(h['event_date'])),
                        lines: [
                          if (str(h['medicine']).isNotEmpty)
                            'Medicine: ${h['medicine']}',
                          if (str(h['description']).isNotEmpty)
                            str(h['description']),
                          if (str(h['vet_name']).isNotEmpty)
                            'Vet: ${h['vet_name']}',
                          if (w.isNotEmpty)
                            'Milk withheld until ${prettyDate(w)}',
                        ],
                        flag: w.isNotEmpty,
                        onDelete: () async {
                          if (await confirmDialog(context, 'Delete record?',
                              'This cannot be undone.',
                              ok: 'Delete', danger: true)) {
                            await Repo.i.deleteHealth(str(h['id']));
                            _refresh();
                          }
                        });
                  }),
                  // Breeding
                  _recordList(
                      breeding,
                      'No breeding records yet.',
                      (b) => _RecordTile(
                            title: cap(str(b['event_type'])),
                            date: prettyDate(str(b['event_date'])),
                            lines: [
                              if (str(b['expected_calving']).isNotEmpty)
                                'Expected calving ${prettyDate(str(b['expected_calving']))}',
                              if (str(b['notes']).isNotEmpty) str(b['notes']),
                            ],
                            onDelete: () async {
                              if (await confirmDialog(context, 'Delete record?',
                                  'This cannot be undone.',
                                  ok: 'Delete', danger: true)) {
                                await Repo.i.deleteBreeding(str(b['id']));
                                _refresh();
                              }
                            },
                          )),
                ]),
              ),
            ]),
          );
        },
      );

  Widget _recordList(
          List<Rec> rows, String empty, _RecordTile Function(Rec) build) =>
      rows.isEmpty
          ? EmptyState(
              icon: Icons.assignment_outlined,
              title: 'Nothing here',
              message: empty)
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
              itemCount: rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) => build(rows[i]),
            );
}

class _RecordTile extends StatelessWidget {
  const _RecordTile(
      {required this.title,
      required this.date,
      required this.lines,
      required this.onDelete,
      this.flag = false});
  final String title, date;
  final List<String> lines;
  final VoidCallback onDelete;
  final bool flag;
  @override
  Widget build(BuildContext context) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, color: C.ink))),
            Text(date, style: subStyle),
            IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 19, color: C.muted),
                onPressed: onDelete),
          ]),
          for (final l in lines)
            Text(l,
                style: TextStyle(
                    fontSize: 12.5,
                    color: l.startsWith('Milk withheld') ? C.red : C.muted,
                    fontWeight: l.startsWith('Milk withheld')
                        ? FontWeight.w800
                        : FontWeight.w500)),
        ]),
      );
}

// ===================================================================== sheets
/// Records a health event. Pass [cowId] to lock it to one cow, or leave null to pick a cow.
Future<void> showHealthSheet(BuildContext context, {String? cowId}) async {
  final cows = cowId == null ? await Repo.i.cows() : <Rec>[];
  if (!context.mounted) return;
  return showSheet<void>(context, (ctx) {
    String? cow = cowId;
    var type = 'treatment';
    var date = today();
    DateTime? withdrawal;
    final medicine = TextEditingController(),
        desc = TextEditingController(),
        vet = TextEditingController();
    return StatefulBuilder(
        builder: (ctx, set) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add health record', style: hStyle),
                  const SizedBox(height: 16),
                  if (cowId == null) ...[
                    DropdownButtonFormField<String>(
                        value: cow,
                        decoration: dec('Cow'),
                        items: [
                          for (final c in cows)
                            DropdownMenuItem(
                                value: str(c['id']),
                                child: Text('${c['name']} (${c['code']})'))
                        ],
                        onChanged: (v) => set(() => cow = v)),
                    const SizedBox(height: 12),
                  ],
                  DropdownButtonFormField<String>(
                      value: type,
                      decoration: dec('Type'),
                      items: [
                        for (final t in healthTypes)
                          DropdownMenuItem(value: t, child: Text(cap(t)))
                      ],
                      onChanged: (v) => set(() => type = v!)),
                  const SizedBox(height: 12),
                  DateField(
                      label: 'Date',
                      value: date,
                      last: DateTime.now(),
                      onChanged: (d) => set(() => date = d!)),
                  const SizedBox(height: 12),
                  TextField(
                      controller: medicine,
                      decoration: dec('Medicine (optional)')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: desc, decoration: dec('Details (optional)')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: vet, decoration: dec('Vet name (optional)')),
                  const SizedBox(height: 12),
                  DateField(
                      label: 'Milk withheld until (optional)',
                      value: withdrawal,
                      allowClear: true,
                      first: date,
                      onChanged: (d) => set(() => withdrawal = d)),
                  const Padding(
                      padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
                      child: Text(
                          'Use the withdrawal period from the vet or the medicine label. Milk from this cow is excluded from saleable stock until then.',
                          style: subStyle)),
                  const SizedBox(height: 18),
                  FilledButton(
                      onPressed: () async {
                        if (cow == null) {
                          toast(ctx, 'Choose a cow', error: true);
                          return;
                        }
                        await Repo.i.addHealth({
                          'cow_id': cow,
                          'event_type': type,
                          'event_date': isoDate(date),
                          'medicine': medicine.text.trim(),
                          'description': desc.text.trim(),
                          'vet_name': vet.text.trim(),
                          'withdrawal_until':
                              withdrawal == null ? null : isoDate(withdrawal!),
                        });
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Save record')),
                ]));
  });
}

Future<void> showBreedingSheet(BuildContext context, String cowId) =>
    showSheet<void>(context, (ctx) {
      var type = 'insemination';
      var date = today();
      DateTime? expected = date.add(const Duration(days: 283));
      final notes = TextEditingController();
      return StatefulBuilder(
          builder: (ctx, set) =>
              Column(mainAxisSize: MainAxisSize.min, children: [
                const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Add breeding record', style: hStyle)),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                    value: type,
                    decoration: dec('Event'),
                    items: const [
                      DropdownMenuItem(
                          value: 'insemination',
                          child: Text('Insemination / service')),
                      DropdownMenuItem(
                          value: 'pregnancy_check',
                          child: Text('Pregnancy check')),
                      DropdownMenuItem(
                          value: 'calving', child: Text('Calving')),
                    ],
                    onChanged: (v) => set(() {
                          type = v!;
                          if (type == 'calving') expected = null;
                        })),
                const SizedBox(height: 12),
                DateField(
                    label: 'Date',
                    value: date,
                    last: DateTime.now(),
                    onChanged: (d) => set(() {
                          date = d!;
                          if (type == 'insemination')
                            expected = d.add(const Duration(days: 283));
                        })),
                if (type != 'calving') ...[
                  const SizedBox(height: 12),
                  DateField(
                      label: 'Expected calving',
                      value: expected,
                      allowClear: true,
                      onChanged: (d) => set(() => expected = d)),
                ],
                const SizedBox(height: 12),
                TextField(
                    controller: notes, decoration: dec('Notes (optional)')),
                const SizedBox(height: 18),
                FilledButton(
                    onPressed: () async {
                      await Repo.i.addBreeding({
                        'cow_id': cowId,
                        'event_type': type,
                        'event_date': isoDate(date),
                        'expected_calving':
                            expected == null ? null : isoDate(expected!),
                        'notes': notes.text.trim(),
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Save record')),
              ]));
    });
