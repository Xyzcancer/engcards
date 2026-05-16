// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_router.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$appRouterHash() => r'f39d6109c6f0cf73f85dea2a811473683c95ba63';

/// See also [appRouter].
@ProviderFor(appRouter)
final appRouterProvider = Provider<GoRouter>.internal(
  appRouter,
  name: r'appRouterProvider',
  debugGetCreateSourceHash:
      const bool.fromEnvironment('dart.vm.product') ? null : _$appRouterHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef AppRouterRef = ProviderRef<GoRouter>;
String _$progressVisitCountHash() =>
    r'490f662e2f7a574cbc74cb039ee2a30516422d8c';

/// Visit counter for the Progress tab. Incremented every time the user
/// switches *to* Progress from a different tab (re-taps of the active
/// tab don't count). ProgressPage keys its count-up animations by this
/// value so the roll-up re-fires on every fresh entry, not just the
/// first mount — research.md R13.
///
/// Copied from [ProgressVisitCount].
@ProviderFor(ProgressVisitCount)
final progressVisitCountProvider =
    NotifierProvider<ProgressVisitCount, int>.internal(
      ProgressVisitCount.new,
      name: r'progressVisitCountProvider',
      debugGetCreateSourceHash:
          const bool.fromEnvironment('dart.vm.product')
              ? null
              : _$progressVisitCountHash,
      dependencies: null,
      allTransitiveDependencies: null,
    );

typedef _$ProgressVisitCount = Notifier<int>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
