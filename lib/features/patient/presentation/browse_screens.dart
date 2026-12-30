import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../../../providers/providers.dart';
import '../../../services/notification_service.dart';
import '../../hospitals/presentation/cards.dart';
import '../../notifications/presentation/notification_screen.dart';

class PatientHomeScreen extends ConsumerWidget {
  const PatientHomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    ref.listen(appointmentsProvider, (_, next) {
      final list = next.value;
      if (list != null) NotificationService.instance.syncReminders(list);
    });
    final branches = ref.watch(branchesProvider(null)).value ?? [];
    final departments = ref.watch(departmentsProvider(null)).value ?? [];
    final departmentNames = {for (final d in departments.where((d) => d.isActive)) d.name}.toList()..sort();

    final scheme = Theme.of(context).colorScheme;
    return AppPage(
      title: 'Hello, ${me.name}',
      actions: [
        const NotificationButton(),
        IconButton(tooltip: 'Profile', onPressed: () => context.push('/profile'), icon: const Icon(Icons.person_rounded)),
      ],
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [scheme.primary, scheme.secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.2),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text(
              'Find the right care',
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -0.3),
            ),
            const SizedBox(height: 4),
            Text(
              'Search hospitals, cities, or departments and book in seconds.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13),
            ),
            const SizedBox(height: 14),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => context.push('/patient/search'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  child: Row(children: [
                    Icon(Icons.search_rounded, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search hospital, city or department',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 44),
                ),
                onPressed: () => context.push('/patient/search'),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Quick appointment booking'),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        NavTile('My appointments', Icons.event_rounded, () => context.push('/patient/appointments')),
        NavTile('Medical history', Icons.medical_information_rounded, () => context.push('/patient/history')),
        const SectionTitle('Upcoming appointments'),
        AsyncView(ref.watch(appointmentsProvider), builder: (list) {
          final upcoming = list.where((a) => a.isUpcoming).toList().reversed.take(3).toList();
          if (upcoming.isEmpty) return const EmptyStateWidget('No upcoming appointments', icon: Icons.event_available);
          return Column(children: [
            for (final a in upcoming) AppointmentCard(a, onTap: () => context.push('/appointment/${a.id}')),
          ]);
        }),
        const SectionTitle('Departments'),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final name in departmentNames)
            ActionChip(
                label: Text(name),
                onPressed: () => context.push('/patient/search?q=${Uri.encodeQueryComponent(name)}')),
        ]),
        const SectionTitle('Hospitals (your city first)'),
        AsyncView(ref.watch(hospitalsProvider), builder: (all) {
          bool near(Hospital h) =>
              me.city.isNotEmpty &&
              branches.any((b) => b.hospitalId == h.id && b.city.toLowerCase() == me.city.toLowerCase());
          final active = all.where((h) => h.isActive).toList()
            ..sort((a, b) => (near(b) ? 1 : 0).compareTo(near(a) ? 1 : 0));
          if (active.isEmpty) return const EmptyStateWidget('No hospitals registered yet');
          return Column(children: [
            for (final h in active.take(6))
              HospitalCard(h,
                  subtitle: near(h) ? 'Has a branch in ${me.city}' : null,
                  onTap: () => context.push('/patient/hospital/${h.id}')),
          ]);
        }),
      ],
    );
  }
}

class HospitalSearchScreen extends ConsumerStatefulWidget {
  const HospitalSearchScreen({super.key, this.initialQuery = ''});
  final String initialQuery;
  @override
  ConsumerState<HospitalSearchScreen> createState() => _HospitalSearchScreenState();
}

typedef _SearchSuggestion = ({String value, String subtitle, IconData icon, String? hospitalId});

class _HospitalSearchScreenState extends ConsumerState<HospitalSearchScreen> {
  late final _queryController = TextEditingController(text: widget.initialQuery);
  final _cityController = TextEditingController();
  final _queryFocus = FocusNode();
  final _cityFocus = FocusNode();
  bool _showQuerySuggestions = false;
  bool _showCitySuggestions = false;

  @override
  void initState() {
    super.initState();
    _queryFocus.addListener(() {
      if (mounted) setState(() => _showQuerySuggestions = _queryFocus.hasFocus);
    });
    _cityFocus.addListener(() {
      if (mounted) setState(() => _showCitySuggestions = _cityFocus.hasFocus);
    });
  }

  @override
  void dispose() {
    _queryController.dispose();
    _cityController.dispose();
    _queryFocus.dispose();
    _cityFocus.dispose();
    super.dispose();
  }

  int _rank(String text, String q) {
    final lower = text.toLowerCase();
    if (q.isEmpty) return 0;
    if (lower.startsWith(q)) return 0;
    return 1;
  }

  List<_SearchSuggestion> _querySuggestions(
    List<Hospital> hospitals,
    List<Branch> branches,
    List<Department> departments,
    String q,
  ) {
    final results = <_SearchSuggestion>[];
    for (final h in hospitals.where((h) => h.isActive)) {
      if (q.isNotEmpty && !h.name.toLowerCase().contains(q)) continue;
      final cities = branches.where((b) => b.hospitalId == h.id).map((b) => b.city).where((c) => c.trim().isNotEmpty).toSet();
      results.add((
        value: h.name,
        subtitle: cities.isEmpty ? 'Hospital' : 'Hospital • ${cities.join(', ')}',
        icon: Icons.local_hospital,
        hospitalId: h.id,
      ));
    }
    final seenDepts = <String>{};
    for (final d in departments) {
      final name = d.name.trim();
      if (name.isEmpty || !seenDepts.add(name.toLowerCase())) continue;
      if (q.isNotEmpty && !name.toLowerCase().contains(q)) continue;
      results.add((
        value: name,
        subtitle: 'Department',
        icon: Icons.medical_services,
        hospitalId: null,
      ));
    }
    results.sort((a, b) {
      final byRank = _rank(a.value, q).compareTo(_rank(b.value, q));
      if (byRank != 0) return byRank;
      final byType = (a.hospitalId == null ? 1 : 0).compareTo(b.hospitalId == null ? 1 : 0);
      if (byType != 0) return byType;
      return a.value.toLowerCase().compareTo(b.value.toLowerCase());
    });
    return results.take(8).toList();
  }

  List<_SearchSuggestion> _citySuggestions(List<Branch> branches, List<Hospital> hospitals, String city) {
    final activeHospitalIds = hospitals.where((h) => h.isActive).map((h) => h.id).toSet();
    final cityHospitals = <String, Set<String>>{};
    final displayNames = <String, String>{};
    for (final b in branches) {
      if (!activeHospitalIds.contains(b.hospitalId)) continue;
      final name = b.city.trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      if (city.isNotEmpty && !key.contains(city)) continue;
      displayNames.putIfAbsent(key, () => name);
      cityHospitals.putIfAbsent(key, () => <String>{}).add(b.hospitalId);
    }
    final results = [
      for (final entry in displayNames.entries)
        (
          value: entry.value,
          subtitle: () {
            final count = cityHospitals[entry.key]!.length;
            return '$count ${count == 1 ? 'hospital' : 'hospitals'}';
          }(),
          icon: Icons.location_city,
          hospitalId: null,
        ),
    ]..sort((a, b) {
        final byRank = _rank(a.value, city).compareTo(_rank(b.value, city));
        if (byRank != 0) return byRank;
        return a.value.toLowerCase().compareTo(b.value.toLowerCase());
      });
    return results.take(8).toList();
  }

  Widget _suggestionsDropdown(List<_SearchSuggestion> items, ValueChanged<_SearchSuggestion> onSelect) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(top: 2, bottom: 8),
      elevation: 4,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              dense: true,
              leading: Icon(items[i].icon, size: 20),
              title: Text(items[i].value),
              subtitle: Text(items[i].subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              onTap: () => onSelect(items[i]),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hospitalsAsync = ref.watch(hospitalsProvider);
    final allHospitals = hospitalsAsync.value ?? [];
    final branches = (ref.watch(branchesProvider(null)).value ?? []).where((b) => b.isActive).toList();
    final departments = (ref.watch(departmentsProvider(null)).value ?? []).where((d) => d.isActive).toList();
    final q = _queryController.text.trim().toLowerCase();
    final city = _cityController.text.trim().toLowerCase();
    final queryItems = _showQuerySuggestions && q.isNotEmpty
        ? _querySuggestions(allHospitals, branches, departments, q)
        : const <_SearchSuggestion>[];
    final cityItems = _showCitySuggestions
        ? _citySuggestions(branches, allHospitals, city)
        : const <_SearchSuggestion>[];

    return AppPage(title: 'Find a hospital', children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextField(
          controller: _queryController,
          focusNode: _queryFocus,
          autofocus: widget.initialQuery.isEmpty,
          decoration: InputDecoration(
            hintText: 'Hospital or department name',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _queryController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _queryController.clear();
                    }),
                  ),
          ),
          onChanged: (_) => setState(() => _showQuerySuggestions = true),
        ),
      ),
      if (queryItems.isNotEmpty)
        _suggestionsDropdown(queryItems, (s) {
          _queryController.text = s.value;
          _queryController.selection = TextSelection.collapsed(offset: s.value.length);
          _queryFocus.unfocus();
          setState(() => _showQuerySuggestions = false);
        }),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextField(
          controller: _cityController,
          focusNode: _cityFocus,
          decoration: InputDecoration(
            hintText: 'City',
            prefixIcon: const Icon(Icons.location_city),
            suffixIcon: _cityController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _cityController.clear();
                    }),
                  ),
          ),
          onChanged: (_) => setState(() => _showCitySuggestions = true),
        ),
      ),
      if (cityItems.isNotEmpty)
        _suggestionsDropdown(cityItems, (s) {
          _cityController.text = s.value;
          _cityController.selection = TextSelection.collapsed(offset: s.value.length);
          _cityFocus.unfocus();
          setState(() => _showCitySuggestions = false);
        }),
      AsyncView(hospitalsAsync, builder: (all) {
        final found = all.where((h) {
          if (!h.isActive) return false;
          final matchesText = q.isEmpty ||
              h.name.toLowerCase().contains(q) ||
              departments.any((d) => d.hospitalId == h.id && d.name.toLowerCase().contains(q));
          final matchesCity =
              city.isEmpty || branches.any((b) => b.hospitalId == h.id && b.city.toLowerCase().contains(city));
          return matchesText && matchesCity;
        }).toList();
        if (found.isEmpty) return const EmptyStateWidget('No matching hospitals', icon: Icons.search_off);
        return Column(children: [
          for (final h in found)
            Builder(builder: (context) {
              final own = branches.where((b) => b.hospitalId == h.id).toList();
              return HospitalCard(h,
                  subtitle: '${own.length} branches: ${own.map((b) => b.city).toSet().join(', ')}',
                  onTap: () => context.push('/patient/hospital/${h.id}'));
            }),
        ]);
      }),
    ]);
  }
}

class HospitalDetailsScreen extends ConsumerWidget {
  const HospitalDetailsScreen(this.hospitalId, {super.key});
  final String hospitalId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Hospital', children: [
        AsyncView(ref.watch(hospitalProvider(hospitalId)), builder: (h) {
          if (h == null) return const EmptyStateWidget('Hospital not found');
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            HospitalCard(h),
            InfoRow('Address', '${h.address}, ${h.city}, ${h.state}'),
            InfoRow('Phone', h.phone),
            InfoRow('E-mail', h.email),
            const SizedBox(height: 16),
            FilledButton(
                onPressed: h.isActive ? () => context.push('/patient/hospital/$hospitalId/branches') : null,
                child: const Text('Choose a branch')),
          ]);
        }),
      ]);
}

class BranchSelectionScreen extends ConsumerWidget {
  const BranchSelectionScreen(this.hospitalId, {super.key});
  final String hospitalId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AppPage(title: 'Select branch', children: [
        AsyncView(ref.watch(branchesProvider(hospitalId)), builder: (all) {
          final active = all.where((b) => b.isActive).toList();
          if (active.isEmpty) return const EmptyStateWidget('No active branches');
          return Column(children: [
            for (final b in active)
              BranchCard(b, onTap: () => context.push('/patient/hospital/$hospitalId/branch/${b.id}')),
          ]);
        }),
      ]);
}

class DepartmentScreen extends ConsumerWidget {
  const DepartmentScreen(this.hospitalId, this.branchId, {super.key});
  final String hospitalId, branchId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doctorsPath = '/patient/hospital/$hospitalId/branch/$branchId/doctors';
    return AppPage(title: 'Departments', children: [
      NavTile('All doctors at this branch', Icons.groups, () => context.push(doctorsPath)),
      AsyncView(ref.watch(departmentsProvider(hospitalId)), builder: (all) {
        final here = all.where((d) => d.branchId == branchId && d.isActive).toList();
        if (here.isEmpty) return const EmptyStateWidget('No departments listed');
        return Column(children: [
          for (final d in here)
            NavTile(d.name, Icons.medical_services, () => context.push('$doctorsPath?dept=${d.id}')),
        ]);
      }),
    ]);
  }
}

class DoctorListScreen extends ConsumerStatefulWidget {
  const DoctorListScreen(this.hospitalId, this.branchId, {super.key, this.departmentId});
  final String hospitalId, branchId;
  final String? departmentId;
  @override
  ConsumerState<DoctorListScreen> createState() => _DoctorListScreenState();
}

class _DoctorListScreenState extends ConsumerState<DoctorListScreen> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final branchName = ref
        .watch(branchesProvider(widget.hospitalId))
        .value
        ?.where((b) => b.id == widget.branchId)
        .firstOrNull
        ?.name;
    return AppPage(title: 'Doctors', children: [
      AppSearchBar(hint: 'Name or specialization', onChanged: (v) => setState(() => _query = v.toLowerCase())),
      AsyncView(ref.watch(doctorsProvider(widget.hospitalId)), builder: (all) {
        final here = all.where((d) =>
            d.isActive &&
            d.branchIds.contains(widget.branchId) &&
            (widget.departmentId == null || d.departmentIds.contains(widget.departmentId)) &&
            '${d.name} ${d.specialization}'.toLowerCase().contains(_query));
        if (here.isEmpty) return const EmptyStateWidget('No doctors found at this branch');
        return Column(children: [
          for (final d in here)
            DoctorCard(
              d,
              branchLabel: branchName,
              onTap: () => context.push('/patient/doctor/${d.id}/${widget.branchId}'),
            ),
        ]);
      }),
    ]);
  }
}
