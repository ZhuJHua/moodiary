import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'startup_contribution.g.dart';

/// The name is included in the reset error if this step fails.
typedef ResetStep = ({String name, Future<void> Function(Ref ref) run});

/// Hooks run in the order supplied by the app, within each phase.
final class StartupContribution {
  const StartupContribution({
    this.onBoot,
    this.onStorageReady,
    this.onAppReady,
    this.onDataStart,
    this.onStartWatchers,
    this.onMaintenance,
    this.onRestore,
    this.onReset,
    this.onDatabaseClosing,
  });

  final void Function(Ref ref)? onBoot;

  /// Starts alongside database opening, after storage and locale are ready.
  final Future<void> Function(Ref ref)? onStorageReady;

  /// After theme initialization, even when migration blocks data startup.
  final void Function(Ref ref)? onAppReady;

  /// After the editor gate refresh, before legacy mood scenes are applied.
  final Future<void> Function(Ref ref)? onDataStart;

  /// After upgrade flags are set, before the embedding watcher starts.
  final void Function(Ref ref)? onStartWatchers;

  /// Launch background work after the first frame, before the embedding drain.
  final void Function(Ref ref)? onMaintenance;

  /// Restore services after background work has been launched.
  final Future<void> Function(Ref ref)? onRestore;

  /// Runs before reset touches platform directories or the database.
  final ResetStep? onReset;

  /// Runs only when clearing an open database failed, before closing it.
  final ResetStep? onDatabaseClosing;
}

@Riverpod(keepAlive: true)
List<StartupContribution> startupContributions(Ref ref) =>
    throw UnimplementedError('startupContributionsProvider must be overridden');
