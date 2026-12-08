import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/tcm_ai_request.dart';
import '../../domain/models/tcm_ai_response.dart';

/// Repository for saving/loading TCM AI journal entries
class TcmAiJournalRepository {
  static const String _journalKey = 'tcm_ai_journal_entries';

  /// Save a request-response pair to journal
  Future<void> saveEntry({
    required TcmAiRequest request,
    required TcmAiResponse response,
    DateTime? timestamp,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final entries = await getEntries();
    
    final entry = {
      'timestamp': (timestamp ?? DateTime.now()).toIso8601String(),
      'request': {
        'main_concern': request.mainConcern,
        'age_range': request.ageRange?.toString(),
        'constitution_notes': request.constitutionNotes,
        'time_course': request.timeCourse,
        'include_food': request.includeFoodSuggestions,
        'include_acupressure': request.includeAcupressure,
        'include_herb_info': request.includeHerbInfo,
        'language': request.language.toString(),
      },
      'response': response.toJson(),
    };
    
    entries.add(entry);
    await prefs.setString(_journalKey, jsonEncode(entries));
  }

  /// Get all journal entries
  Future<List<Map<String, dynamic>>> getEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_journalKey);
    if (jsonString == null || jsonString.isEmpty) {
      return [];
    }
    try {
      final decoded = jsonDecode(jsonString) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (e) {
      return [];
    }
  }

  /// Delete a journal entry by index
  Future<void> deleteEntry(int index) async {
    final entries = await getEntries();
    if (index >= 0 && index < entries.length) {
      entries.removeAt(index);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_journalKey, jsonEncode(entries));
    }
  }

  /// Clear all journal entries
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_journalKey);
  }
}

