import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/platform_utils.dart';
import '../../data/services/codechef_service.dart';
import '../../data/services/codeforces_service.dart';
import '../../data/services/leetcode_service.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/platform_widgets.dart';

/// A device-local watchlist. Compare only ratings from the same platform.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _input = TextEditingController();
  final _ratings = <String, int?>{};
  final _pending = <String>{};
  final _cf = CodeforcesService();
  final _lc = LeetCodeService();
  final _cc = CodeChefService();
  Platform _platform = Platform.leetcode;
  late final SharedPreferences _prefs;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _key => 'friends_${_platform.name}';
  List<String> get _friends => _prefs.getStringList(_key) ?? [];
  Future<void> _load() async {
    _prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _ready = true);
    await _refresh();
  }

  Future<void> _refresh() async {
    final platform = _platform;
    for (final handle in _friends) {
      if (!mounted || platform != _platform) return;
      await _lookup(platform, handle);
    }
  }

  Future<int?> _rating(Platform platform, String handle) async {
    switch (platform) {
      case Platform.codeforces:
        return (await _cf.fetchUserInfo(handle))?.currentRating;
      case Platform.codechef:
        return (await _cc.fetchUserProfile(handle))?.currentRating;
      case Platform.leetcode:
        final info = await _lc.fetchContestInfo(handle);
        return info.profile?.currentRating;
    }
  }

  Future<void> _lookup(Platform p, String handle) async {
    final id = '${p.name}/$handle';
    if (_pending.contains(id)) return;
    setState(() => _pending.add(id));
    int? value;
    try {
      value = await _rating(p, handle).timeout(const Duration(seconds: 15));
    } catch (_) {
      value = null;
    }
    if (!mounted) return;
    setState(() {
      _pending.remove(id);
      _ratings[id] = value;
    });
  }

  void _add() {
    final handle = _input.text.trim();
    if (!RegExp(r'^[\w.-]{1,64}$').hasMatch(handle) ||
        _friends.any((h) => h.toLowerCase() == handle.toLowerCase())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid handle that is new to this list.'),
        ),
      );
      return;
    }
    _prefs.setStringList(_key, [..._friends, handle]);
    _input.clear();
    FocusScope.of(context).unfocus();
    _lookup(_platform, handle);
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<ProfileProvider>().getProfile(_platform);
    return Scaffold(
      appBar: AppBar(
        title: const Text('FRIENDS'),
        actions: [
          IconButton(
            tooltip: 'Refresh ratings',
            onPressed: _ready ? _refresh : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body:
          !_ready
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Compare public ratings',
                    style: AppTypography.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your list is saved locally. Ratings come from each platform.',
                    style: AppTypography.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  SegmentedButton<Platform>(
                    showSelectedIcon: false,
                    segments: [
                      for (final p in Platform.values)
                        ButtonSegment(value: p, label: Text(p.shortName)),
                    ],
                    selected: {_platform},
                    onSelectionChanged: (values) {
                      setState(() => _platform = values.first);
                      _refresh();
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _input,
                    onSubmitted: (_) => _add(),
                    autocorrect: false,
                    decoration: InputDecoration(
                      labelText: '${_platform.displayName} handle',
                      suffixIcon: IconButton(
                        tooltip: 'Add friend',
                        onPressed: _add,
                        icon: const Icon(Icons.person_add_alt),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SurfaceCard(
                    child: Row(
                      children: [
                        PlatformBadge(platform: _platform),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            me == null
                                ? 'Link your handle in Profile'
                                : 'You · ${me.handle}',
                          ),
                        ),
                        Text(
                          me == null || me.currentRating == 0
                              ? '—'
                              : '${me.currentRating}',
                          style: AppTypography.titleLarge,
                        ),
                      ],
                    ),
                  ),
                  for (final handle in _friends)
                    _row(handle, me?.currentRating),
                  if (_friends.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(
                        'Add a friend to compare ${_platform.displayName} ratings.',
                        style: AppTypography.bodyMedium,
                      ),
                    ),
                ],
              ),
    );
  }

  Widget _row(String handle, int? mine) {
    final id = '${_platform.name}/$handle';
    final rating = _ratings[id];
    final delta = (rating ?? 0) - (mine ?? 0);
    final compare =
        (mine ?? 0) == 0 || (rating ?? 0) == 0
            ? ''
            : delta == 0
            ? ' · tied'
            : ' · ${delta.abs()} ${delta > 0 ? 'above' : 'below'} you';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(handle),
      subtitle: Text(
        _pending.contains(id)
            ? 'Loading…'
            : rating == null
            ? 'Rating unavailable'
            : rating == 0
            ? 'Unrated'
            : '$rating$compare',
        style: AppTypography.bodyMedium.copyWith(
          color: AppColors.onSurfaceVariant,
        ),
      ),
      trailing: IconButton(
        tooltip: 'Remove $handle',
        icon: const Icon(Icons.person_remove_outlined),
        onPressed:
            () => setState(() {
              _prefs.setStringList(_key, _friends..remove(handle));
            }),
      ),
    );
  }
}
