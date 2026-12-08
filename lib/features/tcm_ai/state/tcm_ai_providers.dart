import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/models/tcm_ai_request.dart';
import '../domain/models/tcm_ai_response.dart';
import '../data/services/tcm_ai_service.dart';
import '../data/repositories/tcm_ai_journal_repository.dart';

/// Provider for TCM AI service
/// Uses async initialization to load API key from secure storage
final tcmAiServiceProvider = Provider<Future<TcmAiService>>((ref) async {
  return TcmAiService.async();
});

/// Provider for journal repository
final tcmAiJournalRepositoryProvider = Provider<TcmAiJournalRepository>((ref) {
  return TcmAiJournalRepository();
});

/// State for TCM AI form
class TcmAiFormState {
  final String mainConcern;
  final AgeRange? ageRange;
  final String? constitutionNotes;
  final String? timeCourse;
  final bool includeFoodSuggestions;
  final bool includeAcupressure;
  final bool includeHerbInfo;
  final LanguagePreference language;

  const TcmAiFormState({
    this.mainConcern = '',
    this.ageRange,
    this.constitutionNotes,
    this.timeCourse,
    this.includeFoodSuggestions = true,
    this.includeAcupressure = false,
    this.includeHerbInfo = false,
    this.language = LanguagePreference.english,
  });

  TcmAiFormState copyWith({
    String? mainConcern,
    AgeRange? ageRange,
    String? constitutionNotes,
    String? timeCourse,
    bool? includeFoodSuggestions,
    bool? includeAcupressure,
    bool? includeHerbInfo,
    LanguagePreference? language,
  }) {
    return TcmAiFormState(
      mainConcern: mainConcern ?? this.mainConcern,
      ageRange: ageRange ?? this.ageRange,
      constitutionNotes: constitutionNotes ?? this.constitutionNotes,
      timeCourse: timeCourse ?? this.timeCourse,
      includeFoodSuggestions: includeFoodSuggestions ?? this.includeFoodSuggestions,
      includeAcupressure: includeAcupressure ?? this.includeAcupressure,
      includeHerbInfo: includeHerbInfo ?? this.includeHerbInfo,
      language: language ?? this.language,
    );
  }

  TcmAiRequest toRequest() {
    return TcmAiRequest(
      mainConcern: mainConcern,
      ageRange: ageRange,
      constitutionNotes: constitutionNotes,
      timeCourse: timeCourse,
      includeFoodSuggestions: includeFoodSuggestions,
      includeAcupressure: includeAcupressure,
      includeHerbInfo: includeHerbInfo,
      language: language,
    );
  }

  bool get isValid => mainConcern.trim().isNotEmpty;
}

/// Provider for form state
final tcmAiFormStateProvider = StateNotifierProvider<TcmAiFormNotifier, TcmAiFormState>((ref) {
  return TcmAiFormNotifier();
});

class TcmAiFormNotifier extends StateNotifier<TcmAiFormState> {
  TcmAiFormNotifier() : super(const TcmAiFormState());

  void updateMainConcern(String value) {
    state = state.copyWith(mainConcern: value);
  }

  void updateAgeRange(AgeRange? value) {
    state = state.copyWith(ageRange: value);
  }

  void updateConstitutionNotes(String? value) {
    state = state.copyWith(constitutionNotes: value);
  }

  void updateTimeCourse(String? value) {
    state = state.copyWith(timeCourse: value);
  }

  void toggleFoodSuggestions() {
    state = state.copyWith(includeFoodSuggestions: !state.includeFoodSuggestions);
  }

  void toggleAcupressure() {
    state = state.copyWith(includeAcupressure: !state.includeAcupressure);
  }

  void toggleHerbInfo() {
    state = state.copyWith(includeHerbInfo: !state.includeHerbInfo);
  }

  void updateLanguage(LanguagePreference value) {
    state = state.copyWith(language: value);
  }

  void reset() {
    state = const TcmAiFormState();
  }
}

/// State for TCM AI generation result
class TcmAiGenerationState {
  final TcmAiResponse? response;
  final bool isLoading;
  final String? error;
  final DateTime? timestamp;

  const TcmAiGenerationState({
    this.response,
    this.isLoading = false,
    this.error,
    this.timestamp,
  });

  TcmAiGenerationState copyWith({
    TcmAiResponse? response,
    bool? isLoading,
    String? error,
    DateTime? timestamp,
  }) {
    return TcmAiGenerationState(
      response: response ?? this.response,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

/// Provider for generation state
final tcmAiGenerationProvider = StateNotifierProvider<TcmAiGenerationNotifier, TcmAiGenerationState>((ref) {
  return TcmAiGenerationNotifier(ref);
});

class TcmAiGenerationNotifier extends StateNotifier<TcmAiGenerationState> {
  final Ref _ref;

  TcmAiGenerationNotifier(this._ref) : super(const TcmAiGenerationState());

  Future<void> generateGuidance(TcmAiRequest request) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final serviceFuture = _ref.read(tcmAiServiceProvider);
      final service = await serviceFuture;
      final response = await service.generateTcmGuidance(request);
      state = state.copyWith(
        response: response,
        isLoading: false,
        timestamp: DateTime.now(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  void reset() {
    state = const TcmAiGenerationState();
  }
}

