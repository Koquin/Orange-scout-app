import 'package:flutter/material.dart';

import 'app_language.dart';
import 'scout_theme.dart';

enum ScoutTab {
  modes(
    'Game modes',
    Icons.play_circle_outline_rounded,
    Icons.play_circle_filled_rounded,
  ),
  teams('Teams', Icons.groups_outlined, Icons.groups_rounded),
  history('History', Icons.history_rounded, Icons.history_rounded);

  const ScoutTab(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  String localizedLabel(BuildContext context) =>
      context.l(label, switch (this) {
        modes => 'Modos de jogo',
        teams => 'Times',
        history => 'Histórico',
      });

  void open(BuildContext context) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil('/main', (_) => false, arguments: this);
  }
}

class ScoutScaffold extends StatelessWidget {
  const ScoutScaffold({
    super.key,
    this.tab,
    this.appBar,
    this.onTabSelected,
    this.beforeTabChange,
    required this.body,
  });

  /// A null tab omits the bar when the body is already inside the home scaffold.
  final ScoutTab? tab;
  final PreferredSizeWidget? appBar;
  final Widget body;
  final ValueChanged<ScoutTab>? onTabSelected;
  final Future<bool> Function()? beforeTabChange;

  Future<void> _select(BuildContext context, ScoutTab destination) async {
    if (onTabSelected case final callback?) {
      callback(destination);
      return;
    }
    if (beforeTabChange case final canLeave?) {
      if (!await canLeave()) return;
    }
    if (context.mounted) destination.open(context);
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      appBar: appBar,
      body: body,
      bottomNavigationBar: tab == null
          ? null
          : Material(
              color: ScoutColors.background,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: ScoutColors.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: compact ? 52 : 68,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 430),
                        child: Row(
                          children: [
                            for (final destination in ScoutTab.values)
                              Expanded(
                                child: _Destination(
                                  tab: destination,
                                  selected: tab == destination,
                                  compact: compact,
                                  onTap: () => _select(context, destination),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.tab,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final ScoutTab tab;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    onTap: onTap,
    label: tab.localizedLabel(context),
    excludeSemantics: true,
    child: InkWell(
      key: ValueKey('nav-${tab.name}'),
      onTap: onTap,
      child: Center(
        child: Flex(
          direction: compact ? Axis.horizontal : Axis.vertical,
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? ScoutColors.selected : ScoutColors.surface,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: selected ? ScoutColors.accent : ScoutColors.border,
                ),
              ),
              child: SizedBox(
                width: compact ? 31 : 36,
                height: compact ? 29 : 33,
                child: Icon(
                  selected ? tab.selectedIcon : tab.icon,
                  size: compact ? 18 : 21,
                  color: selected ? ScoutColors.accent : ScoutColors.muted,
                ),
              ),
            ),
            SizedBox(width: compact ? 6 : 0, height: compact ? 0 : 4),
            Flexible(
              child: Text(
                tab.localizedLabel(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? ScoutColors.accent : ScoutColors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
