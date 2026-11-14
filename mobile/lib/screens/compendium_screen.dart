// The Compendium — search and browse every content record installed on
// this device (the bundled SRD plus any future content modules), fully
// offline. Categories group records by type; the search field at the
// top queries all categories at once.
//
// Server-published lore modules remain reachable from here when logged
// in, via the tile at the bottom of the category list.

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../compendium/categories.dart';
import '../compendium/filters.dart';
import '../services/content_store.dart';
import '../services/server_connection.dart';
import '../widgets/content_form.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/source_badge.dart';
import 'modules_browse_screen.dart';

class CompendiumScreen extends StatefulWidget {
  const CompendiumScreen({
    super.key,
    required this.content,
    required this.connection,
  });

  final ContentStore content;
  final ServerConnection connection;

  @override
  State<CompendiumScreen> createState() => _CompendiumScreenState();
}

class _CompendiumScreenState extends State<CompendiumScreen> {
  static const _searchLimit = 25;

  final _searchCtl = TextEditingController();
  ContentLookups _lookups = const ContentLookups();
  Map<String, int> _counts = const {};
  Map<String, List<Map<String, dynamic>>> _results = const {};
  int _searchSeq = 0;

  @override
  void initState() {
    super.initState();
    _loadStatic();
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    super.dispose();
  }

  Future<void> _loadStatic() async {
    final lookups = await ContentLookups.load(widget.content);
    final counts = <String, int>{
      for (final c in compendiumCategories)
        c.table: await widget.content.count(c.table),
    };
    if (!mounted) return;
    setState(() {
      _lookups = lookups;
      _counts = counts;
    });
  }

  Future<void> _search(String query) async {
    final seq = ++_searchSeq;
    if (query.trim().isEmpty) {
      setState(() => _results = const {});
      return;
    }
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final category in compendiumCategories) {
      final rows = await widget.content.listNamed(
        category.table,
        query: query,
        limit: _searchLimit,
      );
      if (rows.isNotEmpty) grouped[category.table] = rows;
    }
    // A newer keystroke superseded this query while it ran.
    if (!mounted || seq != _searchSeq) return;
    setState(() => _results = grouped);
  }

  @override
  Widget build(BuildContext context) {
    final searching = _searchCtl.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Compendium')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchCtl,
              decoration: InputDecoration(
                hintText: 'Search spells, creatures, items…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searching
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear',
                        onPressed: () {
                          _searchCtl.clear();
                          _search('');
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: _search,
            ),
          ),
          Expanded(child: searching ? _searchResults() : _categoryList()),
        ],
      ),
    );
  }

  Widget _categoryList() {
    final loggedIn = widget.connection.isLoggedIn;
    return ListView(
      children: [
        for (final category in compendiumCategories)
          ListTile(
            leading: Icon(category.icon),
            title: Text(category.label),
            trailing: Text(
              '${_counts[category.table] ?? ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CompendiumCategoryScreen(
                  content: widget.content,
                  category: category,
                  lookups: _lookups,
                ),
              ),
            ),
          ),
        if (loggedIn) ...[
          const Divider(),
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('Server modules'),
            subtitle: const Text('Lore modules published on your server'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    ModulesBrowseScreen(connection: widget.connection),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _searchResults() {
    if (_results.isEmpty) {
      return const Center(child: Text('No matches.'));
    }
    return ListView(
      children: [
        for (final entry in _results.entries) ...[
          _GroupHeader(label: categoryFor(entry.key).label),
          for (final record in entry.value)
            _EntryTile(
              record: record,
              category: categoryFor(entry.key),
              lookups: _lookups,
              content: widget.content,
            ),
        ],
      ],
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.record,
    required this.category,
    required this.lookups,
    this.content,
    this.onChanged,
  });

  final Map<String, dynamic> record;
  final CompendiumCategory category;
  final ContentLookups lookups;

  /// When provided, the entry screen can offer edit/delete for homebrew.
  final ContentStore? content;

  /// Invoked when the entry screen reports a homebrew edit/delete, so the
  /// list can refresh.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    // Class lists render as a hierarchy: bold base classes, indented
    // subclasses (whose subtitle the indentation makes redundant).
    final isClassTable = category.table == 'class';
    final isSubclass = isClassTable && record['subclass_of'] != null;
    final subtitle = isSubclass ? null : category.subtitle(record, lookups);
    final source = lookups.sourceSlugOf(record);
    return ListTile(
      contentPadding: isSubclass
          ? const EdgeInsetsDirectional.only(start: 40, end: 16)
          : null,
      title: Text(
        category.displayName(record),
        style: isClassTable && !isSubclass
            ? const TextStyle(fontWeight: FontWeight.bold)
            : null,
      ),
      subtitle: (subtitle == null || subtitle.isEmpty) ? null : Text(subtitle),
      trailing: source == null ? null : SourceBadge(source),
      onTap: () async {
        final changed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => CompendiumEntryScreen(
              record: record,
              category: category,
              lookups: lookups,
              content: content,
            ),
          ),
        );
        if (changed == true) onChanged?.call();
      },
    );
  }
}

class CompendiumCategoryScreen extends StatefulWidget {
  const CompendiumCategoryScreen({
    super.key,
    required this.content,
    required this.category,
    required this.lookups,
  });

  final ContentStore content;
  final CompendiumCategory category;
  final ContentLookups lookups;

  @override
  State<CompendiumCategoryScreen> createState() =>
      _CompendiumCategoryScreenState();
}

class _CompendiumCategoryScreenState extends State<CompendiumCategoryScreen> {
  final _searchCtl = TextEditingController();
  late final List<FilterDimension> _dimensions = filterDimensionsFor(
    widget.category.table,
  );
  late final List<PickerSort> _sorts = sortOptionsFor(widget.category.table);
  late final FilterState _filters = FilterState(_sorts.first);

  List<Map<String, dynamic>>? _all;
  String _query = '';

  @override
  void initState() {
    super.initState();
    widget.content.listNamed(widget.category.table).then((rows) {
      if (mounted) setState(() => _all = rows);
    });
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final rows = await widget.content.listNamed(widget.category.table);
    if (mounted) setState(() => _all = rows);
  }

  Future<void> _createEntry() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContentFormScreen(
          content: widget.content,
          category: widget.category.table,
        ),
      ),
    );
    if (saved == true) await _reload();
  }

  List<Map<String, dynamic>> get _visible {
    final all = _all;
    if (all == null) return const [];
    final q = _query.trim().toLowerCase();
    final rows = [
      for (final r in all)
        if ((q.isEmpty || '${r['name']}'.toLowerCase().contains(q)) &&
            matchesFilters(r, _dimensions, _filters.selections))
          r,
    ];
    rows.sort((a, b) => _filters.sort.compare(a, b, widget.lookups));
    if (widget.category.table == 'class') return _groupClasses(rows);
    return rows;
  }

  // Classes list as a hierarchy: each base class, then its subclasses;
  // orphaned subclasses (parent filtered out by search) trail.
  List<Map<String, dynamic>> _groupClasses(List<Map<String, dynamic>> rows) {
    final subsByParent = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      if (r['subclass_of'] case final String parent) {
        subsByParent.putIfAbsent(parent, () => []).add(r);
      }
    }
    return [
      for (final r in rows)
        if (r['subclass_of'] == null) ...[
          r,
          ...subsByParent.remove(r['uuid']) ?? const [],
        ],
      for (final orphans in subsByParent.values) ...orphans,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final rows = _visible;
    return Scaffold(
      appBar: AppBar(title: Text(widget.category.label)),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('New'),
        onPressed: _createEntry,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtl,
                    decoration: InputDecoration(
                      hintText:
                          'Filter ${widget.category.label.toLowerCase()}…',
                      prefixIcon: const Icon(Icons.search),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (q) => setState(() => _query = q),
                  ),
                ),
                if (_dimensions.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Badge.count(
                    count: _filters.activeCount,
                    isLabelVisible: _filters.activeCount > 0,
                    child: IconButton(
                      icon: const Icon(Icons.filter_list),
                      tooltip: 'Filter & sort',
                      onPressed: _all == null
                          ? null
                          : () => showContentFilterSheet(
                              context: context,
                              dimensions: _dimensions,
                              sorts: _sorts,
                              lookups: widget.lookups,
                              records: _all!,
                              state: _filters,
                              onChanged: () => setState(() {}),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: _all == null
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? const Center(child: Text('No matches.'))
                : ListView.builder(
                    itemCount: rows.length,
                    itemBuilder: (_, i) => _EntryTile(
                      record: rows[i],
                      category: widget.category,
                      lookups: widget.lookups,
                      content: widget.content,
                      onChanged: _reload,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class CompendiumEntryScreen extends StatelessWidget {
  const CompendiumEntryScreen({
    super.key,
    required this.record,
    required this.category,
    required this.lookups,
    this.content,
  });

  final Map<String, dynamic> record;
  final CompendiumCategory category;
  final ContentLookups lookups;

  /// When set, homebrew (local-module) records gain edit/delete actions.
  final ContentStore? content;

  Future<void> _edit(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ContentFormScreen(
          content: content!,
          category: category.table,
          existing: record,
        ),
      ),
    );
    // The edited record isn't re-fetched here; pop so the list reloads and
    // shows the updated entry.
    if (saved == true && context.mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete entry?'),
        content: const Text('This permanently deletes the entry.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await content!.deleteRecord(category.table, record['uuid'] as String);
    if (context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final facts = _facts();
    final sections = _sections();
    final description = _description();
    final store = content;
    final moduleUuid = record['content_module_uuid'] as String?;
    return Scaffold(
      appBar: AppBar(
        title: Text(category.displayName(record)),
        actions: [
          if (store != null && moduleUuid != null)
            FutureBuilder<bool>(
              future: store.isLocalModule(moduleUuid),
              builder: (context, snap) {
                if (snap.data != true) return const SizedBox.shrink();
                return PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') _edit(context);
                    if (v == 'delete') _delete(context);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (category.subtitle(record, lookups) case final String s
              when s.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(s, style: Theme.of(context).textTheme.titleSmall),
            ),
          if (facts.isNotEmpty) ...[
            if (category.table == 'class') ...[
              Text(
                'Core traits',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (label, value) in facts)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 120,
                              child: Text(
                                label,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                            Expanded(child: Text(value)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (description != null && description.isNotEmpty) ...[
            MarkdownBody(data: description),
            const SizedBox(height: 16),
          ],
          for (final (title, entries) in sections) ...[
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final (name, desc) in entries)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(name, style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 4),
                      MarkdownBody(data: desc),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
          // Provenance trails the playable content — valuable when
          // planning, not during a session.
          if (lookups.sourceNameOf(record) case final String source) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Source: $source',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _description() => switch (category.table) {
    'spell' => [
      record['description'] as String? ?? '',
      if (record['higher_level'] case final String h when h.isNotEmpty)
        '**At higher levels.** $h',
    ].join('\n\n'),
    _ => record['desc'] as String?,
  };

  // Prefer the structured languages_list (FK UUIDs → names); fall back to
  // the SRD free-text `languages` string for imported creatures.
  String _creatureLanguages(Map<String, dynamic> r) {
    if (r['languages_list'] case final List<dynamic> ids when ids.isNotEmpty) {
      final names = [
        for (final id in ids)
          if (lookups.nameOf(lookups.languages, id) case final String n) n,
      ];
      if (names.isNotEmpty) return (names..sort()).join(', ');
    }
    return r['languages'] as String? ?? '';
  }

  List<(String, String)> _facts() {
    final r = record;
    switch (category.table) {
      case 'spell':
        return [
          if (r['casting_time'] case final String v)
            ('Casting time', humanizeSlug(v)),
          if (spellRangeText(r) case final String v) ('Range', v),
          if (r['duration'] case final String v) ('Duration', humanizeSlug(v)),
          ('Components', _spellComponents(r)),
          if (r['concentration'] == true) ('Concentration', 'Yes'),
          if (r['ritual'] == true) ('Ritual', 'Yes'),
        ];
      case 'creature':
        return [
          if (r['alignment'] case final String v when v.isNotEmpty)
            ('Alignment', v),
          if (r['armor_class'] case final num v)
            (
              'Armor class',
              '${v.truncate()}${r['armor_detail'] is String && (r['armor_detail'] as String).isNotEmpty ? ' (${r['armor_detail']})' : ''}',
            ),
          if (r['hit_points'] case final num v)
            (
              'Hit points',
              '${v.truncate()}${r['hit_dice'] is String ? ' (${r['hit_dice']})' : ''}',
            ),
          if (_speeds(r) case final String v when v.isNotEmpty) ('Speed', v),
          if (r['ability_scores'] case final Map<String, dynamic> scores)
            ('Abilities', _abilityLine(scores)),
          if (r['experience_points'] case final num v)
            ('XP', '${v.truncate()}'),
          if (_creatureLanguages(r) case final String v when v.isNotEmpty)
            ('Languages', v),
        ];
      case 'class':
        return [
          if (r['hit_dice'] != null) ('Hit die', 'd${r['hit_dice']}'),
          if (_primaryAbility(r) case final String v when v.isNotEmpty)
            ('Primary ability', v),
          if (r['prof_saving_throws'] case final String v) ('Saving throws', v),
          if (r['prof_armor'] case final String v) ('Armor', v),
          if (r['prof_weapons'] case final String v) ('Weapons', v),
          if (skillChoiceText(r['prof_skills']) case final String v)
            ('Skills', v),
        ];
      case 'species':
        return [
          if (lookups.nameOf(lookups.sizes, r['size']) case final String v)
            ('Size', v),
          if (r['speed'] case final num v) ('Speed', '${v.truncate()} ft.'),
          if (r['asi_desc'] case final String v when v.isNotEmpty)
            ('Ability scores', v),
        ];
      case 'feat':
        return [
          if (r['prerequisite'] case final String v when v.isNotEmpty)
            ('Prerequisite', v),
        ];
      case 'item':
        return [
          if (lookups.nameOf(lookups.itemCategories, r['category_uuid'])
              case final String v)
            ('Category', v),
          if (r['cost'] case final String v) ('Cost', '$v gp'),
          if (r['weight'] case final num v) ('Weight', '$v lb.'),
          if (r['is_magic'] == true && r['rarity'] is String)
            ('Rarity', humanizeSlug(r['rarity'] as String)),
          if (r['requires_attunement'] == true) ('Attunement', 'Required'),
        ];
      case 'weapon':
        return [
          ('Category', r['is_simple'] == true ? 'Simple' : 'Martial'),
          if (r['damage_dice'] case final String v)
            ('Damage', '$v ${r['damage_type'] ?? ''}'.trim()),
          if (_weaponProperties(r) case final String v when v.isNotEmpty)
            ('Properties', v),
        ];
      case 'armor':
        return [
          if (r['category'] case final String v) ('Category', humanizeSlug(v)),
          if (armorClassText(r) case final String v) ('Armor class', v),
          if (r['grants_stealth_disadvantage'] == true)
            ('Stealth', 'Disadvantage'),
        ];
      default:
        return const [];
    }
  }

  List<(String, List<(String, String)>)> _sections() {
    List<(String, String)> namedList(Object? value) => [
      for (final e in value as List<dynamic>? ?? const [])
        if (e case {'name': final String name, 'desc': final String desc})
          (name, desc),
    ];
    final sections = switch (category.table) {
      'species' => [('Traits', namedList(record['traits']))],
      'background' => [('Benefits', namedList(record['benefits']))],
      'feat' => [('Benefits', namedList(record['benefits']))],
      'class' => [('Features', namedList(record['features']))],
      'creature' => [('Actions', namedList(record['actions']))],
      _ => <(String, List<(String, String)>)>[],
    };
    return sections.where((s) => s.$2.isNotEmpty).toList();
  }

  // "Strength or Dexterity" / "Dexterity and Wisdom" from the class's
  // primary_abilities OR-of-AND groups.
  String _primaryAbility(Map<String, dynamic> r) => [
    for (final group in r['primary_abilities'] as List<dynamic>? ?? [])
      if (group is List) group.map((a) => humanizeSlug('$a')).join(' and '),
  ].join(' or ');

  String _spellComponents(Map<String, dynamic> r) {
    final parts = [
      if (r['verbal'] == true) 'V',
      if (r['somatic'] == true) 'S',
      if (r['material'] == true)
        r['material_specified'] is String &&
                (r['material_specified'] as String).isNotEmpty
            ? 'M (${r['material_specified']})'
            : 'M',
    ];
    return parts.isEmpty ? 'None' : parts.join(', ');
  }

  String _speeds(Map<String, dynamic> r) {
    final speed = r['speed'];
    if (speed is! Map<String, dynamic>) return '';
    return speed.entries
        .where((e) => e.value is num && (e.value as num) > 0)
        .map((e) => '${e.key} ${(e.value as num).truncate()} ft.')
        .join(', ');
  }

  String _abilityLine(Map<String, dynamic> scores) => [
    for (final key in const [
      'strength',
      'dexterity',
      'constitution',
      'intelligence',
      'wisdom',
      'charisma',
    ])
      if (scores[key] case final num v)
        '${key.substring(0, 3).toUpperCase()} ${v.truncate()}',
  ].join(' · ');

  String _weaponProperties(Map<String, dynamic> r) => [
    for (final p in r['properties'] as List<dynamic>? ?? const [])
      if (p case {'property_uuid': final String uuid})
        [
          lookups.weaponProperties[uuid] ?? 'Unknown',
          if (p['detail'] case final String d when d.isNotEmpty) '($d)',
        ].join(' '),
  ].join(', ');
}
