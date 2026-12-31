import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/preferences_service.dart';

final onboardingProvider = NotifierProvider<OnboardingNotifier, bool>(
  OnboardingNotifier.new,
);

/// Manages whether the user has completed initial onboarding.
class OnboardingNotifier extends Notifier<bool> {
  late final PreferencesService _preferences;

  @override
  bool build() {
    _preferences = ref.watch(preferencesServiceProvider);
    return _preferences.loadOnboardingCompleted();
  }

  Future<void> completeOnboarding() async {
    state = true;
    await _preferences.saveOnboardingCompleted(true);
  }
}
