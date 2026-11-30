// The four-tab shell.
//
// Today · Sleep · Activity · Health. Stable: the contents personalise, the
// mental map does not. Each domain owns an accent, so colour tells you where
// you are before the label does. Profile is not a tab; every tab's header
// carries the avatar into it.
//
// There is no fifth tab, and the type system is what says so — [ShellDomain]
// is a closed enum and [AppShell] takes a builder keyed by it, so "just add a
// tab for X" is a change to this file with a reviewer attached, not something
// a screen can do on its own. Anything that feels like another destination is
// a section or a pushed screen inside the domain that owns it.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../l10n/app_localizations.dart';
import 'grammar.dart';
import 'theme.dart';
import 'observatory.dart';
import 'sukun/sukun_home.dart';
import '../sky/sky_clock.dart';
import '../sky/sky_model.dart';
import '../weather/weather.dart';

/// The four primary destinations, in bar order.
enum ShellDomain {
  today('Today', LucideIcons.house, C.domHome),
  sleep('Sleep', LucideIcons.moon, C.domSleep),
  activity('Activity', LucideIcons.activity, C.domMove),
  health('Health', LucideIcons.heart, C.domHealth);

  const ShellDomain(this.label, this.icon, this.accent);

  final String label;
  final IconData icon;

  /// [label] in the user's language. Own keys rather than the screen titles,
  /// so two tabs can never end up with the same translated word.
  String title(BuildContext c) {
    final l = AppLocalizations.of(c);
    return switch (this) {
          ShellDomain.today => l?.tabToday,
          ShellDomain.sleep => l?.tabSleep,
          ShellDomain.activity => l?.tabActivity,
          ShellDomain.health => l?.tabHealth,
        } ??
        label;
  }

  /// The domain's pigment. Use `P.of(context).on(accent)` for text and
  /// `.fill(accent)` for a filled surface — the raw value is not AA-safe.
  final Color accent;
}

// There is no `Domain` InheritedWidget. There was one, promising that a screen
// "and anything it pushes" could pick up its accent without threading it — but
// nothing ever read it, and a pushed route could not have: `MaterialApp.home`
// is the gate, so `Navigator.of` pushes above the shell entirely. Screens take
// their accent as a parameter, which is honest about where it comes from.

class AppShell extends StatefulWidget {
  /// Builds the body of one domain. Called lazily — a tab is not built until
  /// it is first selected, then kept alive by the [IndexedStack].
  final Widget Function(BuildContext context, ShellDomain domain) builder;

  final ShellDomain initial;

  /// Notified on every tab change, including a re-tap of the current tab
  /// (which domains conventionally use to scroll to top) and a return via Back.
  final void Function(ShellDomain domain)? onSelect;

  /// Pinned between the domain and the tab bar, above every tab. This is not
  /// a general slot — it exists for state that is RUNNING and is not on
  /// screen, which today means a minimised workout. A domain's own content
  /// belongs inside the domain.
  final Widget? banner;

  /// External selection control. When provided, the shell follows changes to
  /// it and switches tabs WITHOUT being recreated, so a programmatic jump
  /// (a notification deep link) keeps every visited tab's state — scroll
  /// position included — alive in the [IndexedStack].
  final ValueNotifier<ShellDomain>? selection;

  const AppShell({
    super.key,
    required this.builder,
    this.initial = ShellDomain.today,
    this.onSelect,
    this.banner,
    this.selection,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late ShellDomain _current = widget.initial;
  late final Set<ShellDomain> _built = {widget.initial};
  // Tabs are kept alive, not pushed onto the Navigator. Keep their history
  // here so Android Back can return to the previous tab. A restored tab or
  // cold-launch deep link has Today as its way back into the app.
  late final List<ShellDomain> _history = [
    if (widget.initial != ShellDomain.today) ShellDomain.today,
  ];

  @override
  void initState() {
    super.initState();
    widget.selection?.addListener(_followSelection);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selection != oldWidget.selection) {
      oldWidget.selection?.removeListener(_followSelection);
      widget.selection?.addListener(_followSelection);
      // Reconcile with the new notifier's current value. didUpdateWidget
      // runs during the build phase, so the onSelect callback is deferred
      // to after the frame — it may setState on the parent.
      final s = widget.selection;
      if (s != null && s.value != _current) {
        final d = s.value;
        _select(d, notify: false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          // Discard the callback if the shell was unmounted, the notifier
          // was swapped, or the selection moved on since scheduling —
          // reporting the stale domain would write it back via onSelect.
          if (mounted && widget.selection == s && s.value == d) {
            widget.onSelect?.call(d);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    widget.selection?.removeListener(_followSelection);
    super.dispose();
  }

  void _followSelection() {
    final s = widget.selection;
    if (s == null) return;
    if (s.value != _current) _select(s.value);
  }

  void _select(ShellDomain d, {bool notify = true}) {
    setState(() {
      // Each tab at most once, most recent last, so switching back and forth
      // between two tabs does not add a Back press per switch. Today stays in
      // as the way back into the app even while it is the tab on screen.
      if (d != _current) {
        _history.remove(_current);
        // Leaving Today puts it back at the bottom, never on top: it is the
        // last stop before Back leaves the app.
        if (_current == ShellDomain.today) {
          _history.insert(0, _current);
        } else {
          _history.add(_current);
        }
        if (d != ShellDomain.today) _history.remove(d);
      }
      _current = d;
      _built.add(d);
    });
    if (notify) widget.onSelect?.call(d);
  }

  void _back() {
    if (_history.isEmpty) return;
    setState(() {
      _current = _history.removeLast();
      _built.add(_current);
    });
    widget.onSelect?.call(_current);
  }

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    return PopScope<Object?>(
      canPop: _history.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: p.bg,
        extendBody: true,
        body: Stack(children: [
          // Sukun's live sky behind the whole Today tab, under the status bar
          // too; the other tabs get Sukun's still night sky in the dark theme.
          if (_current == ShellDomain.today)
            Positioned.fill(
              child: ListenableBuilder(
                listenable: Listenable.merge([SkyClock.instance, Weather.instance]),
                builder: (c, _) {
                  final now = SkyClock.instance.now;
                  final sky = SkyModel.state(now, SkyDays.on(now), dark: false); // Today's sky follows the time, not dark mode
                  final w = Weather.instance.now;
                  // The status bar's icons follow the sky too: dark over a
                  // bright morning, light at night.
                  return AnnotatedRegion<SystemUiOverlayStyle>(
                    value: sky.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
                    child: Stack(fit: StackFit.expand, children: [
                      SukunSkyBackdrop(sky: sky, anchored: true, weather: w),
                      // Rain falls in front of the sky and the sea, behind
                      // the cards.
                      if (w != null && w.raining) SukunRain(strength: w.rainStrength, night: sky.isNight),
                    ]),
                  );
                },
              ),
            )
          else
            // Observatory: each tab is lit by the part of the sky it is about.
            Positioned.fill(
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value: p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
                  child: ObsBackdrop(
                    accent: _current.accent,
                    accent2: _current == ShellDomain.sleep ? C.indigo : null,
                    seed: _current.index + 3))),
          SafeArea(
          child: Column(
            children: [
              Expanded(
                // A soft fade into the tab bar, as the App Store does, rather
                // than a hard edge where the scroll area ends.
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  // Not on Today: there the fade would rub out the sea itself
                  // and show the sky through it as a band (owner, on device).
                  shaderCallback: (r) => LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _current == ShellDomain.today
                        ? const [C.white, C.white, C.white]
                        : const [C.white, C.white, O.clear],
                    stops: [0, 1 - (S.x6 / (r.height <= 0 ? 1 : r.height)).clamp(0.0, 1.0), 1],
                  ).createShader(r),
                  child: IndexedStack(
                  index: _current.index,
                  children: [
                    // An unvisited tab is an empty box, not a built screen — the
                    // old shell built all forty screens' worth of state on launch.
                    for (final d in ShellDomain.values)
                      if (_built.contains(d) && d == ShellDomain.today)
                        // The sea only moves while Today is the tab on screen.
                        TickerMode(enabled: _current == ShellDomain.today, child: ListenableBuilder(
                          listenable: SkyClock.instance,
                          builder: (c, _) {
                            final now = SkyClock.instance.now;
                            final light = SkyModel.state(now, SkyDays.on(now), dark: false).light;
                            return Theme(
                              data: light ? _lightTheme : _darkTheme,
                              child: Builder(builder: (c) => widget.builder(c, d)),
                            );
                          },
                        ))
                      else if (_built.contains(d))
                        widget.builder(c, d)
                      else
                        const SizedBox.shrink(),
                  ],
                ),
                ),
              ),
              if (widget.banner != null) widget.banner!,
            ],
          ),
        ),
        ]),
        // On Today the bar follows the sky (bright glass by day), like the
        // page above it; the other tabs follow the app's appearance.
        bottomNavigationBar: _current == ShellDomain.today
            ? ListenableBuilder(
                listenable: SkyClock.instance,
                builder: (c, _) {
                  final now = SkyClock.instance.now;
                  final light = SkyModel.state(now, SkyDays.on(now), dark: false).light;
                  return Theme(
                    data: light ? _lightTheme : _darkTheme,
                    child: _TabBar(current: _current, onTap: _select),
                  );
                },
              )
            : _TabBar(current: _current, onTap: _select),
      ),
    );
  }
}

final ThemeData _lightTheme = buildTheme(Brightness.light);
final ThemeData _darkTheme = buildTheme(Brightness.dark);

class _TabBar extends StatelessWidget {
  final ShellDomain current;
  final ValueChanged<ShellDomain> onTap;

  const _TabBar({required this.current, required this.onTap});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    // Like the App Store's iOS 26 bar: a floating capsule of real frosted
    // glass (what is behind it is blurred, not covered), a clear tint, a
    // bright rim. No drop shadow: under glass it shows through as a slab.
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: S.x2),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(S.x5, 0, S.x5, 0),
        child: ClipRRect(
          borderRadius: R.rPill,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: R.rPill,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: p.dark ? const [O.barTop, O.barBottom] : const [O.barTopLight, O.barBottomLight],
            ),
            border: p.dark ? const GradientBoxBorder() : Border.all(color: O.lightGlassEdge),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final d in ShellDomain.values)
                  Expanded(
                    child: _Tab(
                      domain: d,
                      on: d == current,
                      onTap: () => onTap(d),
                    ),
                  ),
              ],
            ),
          ),
        ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final ShellDomain domain;
  final bool on;
  final VoidCallback onTap;

  const _Tab({required this.domain, required this.on, required this.onTap});

  @override
  Widget build(BuildContext c) {
    final p = P.of(c);
    // Sukun has one accent: every selected tab is champagne.
    // App Store: the selected tab tinted, the others in the label colour.
    final ink = on ? (p.dark ? p.on(C.champagne) : O.goldInk) : p.ink;
    final label = domain.title(c);
    return Semantics(
      selected: on,
      child: Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: AnimatedContainer(
          duration: motion(c, Motion.base),
          // FigCraft: the selected tab is a wide pill filling its quarter.
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
          decoration: BoxDecoration(
            color: on ? (p.dark ? O.tabPill : O.tabPillLight) : O.clear,
            borderRadius: R.rPill,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(domain.icon, size: 22, color: ink),
              const SizedBox(height: 2),
              Text(
                label,
                textAlign: TextAlign.center,
                style: FO.tab.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
