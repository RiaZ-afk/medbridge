import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:translator/translator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'services/note_storage.dart';
import 'services/transcript_storage.dart';
import 'services/theme_storage.dart';
import 'services/language_storage.dart';
import 'data/db/app_database.dart';
import 'data/repositories/drift_medbridge_repository.dart';
import 'data/repositories/medbridge_repository.dart';
import 'data/services/rxnorm_api_client.dart' show RxNormApiClient, RxNormMedication;
import 'data/services/openfda_api_client.dart' show OpenFdaApiClient, OpenFdaMedicationInfo;
import 'data/services/medlineplus_api_client.dart'
    show MedlinePlusApiClient, MedlinePlusMedicationInfo;

// Global repository instance (initialized in main)
MedbridgeRepository? _repository;
Completer<void>? _repositoryInitialized;

/// Initialize the database and repository
Future<void> initializeRepository() async {
  if (_repositoryInitialized != null) {
    return _repositoryInitialized!.future;
  }
  
  _repositoryInitialized = Completer<void>();
  
  try {
    final database = AppDatabase();
    // Initialize database (seeds on first run)
    // This is async and won't block the main thread
    // On web, seedImport may fail due to sql.js issues, but programmatic population will handle it
    try {
      await database.initialize();
      debugPrint('Database initialized successfully');
      
      // On web, give the database a moment to fully settle after initialization
      // This helps ensure IndexedDB is ready for queries
      await Future.delayed(const Duration(milliseconds: 200));
      
      // Verify database is accessible by doing a quick query through repository
      try {
        final testRepo = DriftMedbridgeRepository(database);
        final testResults = await testRepo.searchMedications('', sortBy: MedicationSortBy.nameEn);
        debugPrint('Database verification: ${testResults.length} medication(s) found');
      } catch (verifyError) {
        debugPrint('Database verification query failed (may be normal if empty): $verifyError');
      }
    } catch (e) {
      // Log but don't fail - database might work without seed data
      // The initialize() method now handles errors gracefully and uses fallbacks
      debugPrint('Database initialization warning (this may be normal on web): $e');
    }
    _repository = DriftMedbridgeRepository(database);
    _repositoryInitialized!.complete();
  } catch (e) {
    debugPrint('Error initializing repository: $e');
    // Try to create repository anyway - database might still be usable
    try {
      final database = AppDatabase();
      _repository = DriftMedbridgeRepository(database);
      _repositoryInitialized!.complete();
    } catch (e2) {
      debugPrint('Failed to create repository even with fallback: $e2');
      // Complete with error but don't rethrow - app can still run
      _repositoryInitialized!.completeError(e2);
    }
  }
}

/// Get the repository instance (waits for initialization if needed)
Future<MedbridgeRepository> getRepository() async {
  if (_repository == null) {
    try {
      await initializeRepository();
    } catch (e) {
      debugPrint('Repository initialization failed: $e');
      // If initialization failed, try to create a new database instance
      try {
        final database = AppDatabase();
        _repository = DriftMedbridgeRepository(database);
      } catch (e2) {
        debugPrint('Failed to create fallback repository: $e2');
        rethrow;
      }
    }
  }
  if (_repository == null) {
    throw StateError('Repository could not be initialized');
  }
  return _repository!;
}

/// Get the repository instance synchronously (may throw if not initialized)
MedbridgeRepository get repository {
  if (_repository == null) {
    throw StateError('Repository not initialized. Use getRepository() or wait for initialization.');
  }
  return _repository!;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize repository in background - don't block app startup
  initializeRepository().catchError((error) {
    debugPrint('Error initializing repository: $error');
  });
  runApp(
    const ProviderScope(
      child: MedbridgeApp(),
    ),
  );
}

// Translation helper class
class AppTranslations {
  static String translate(String english, String chinese, bool isChinese) {
    return isChinese ? chinese : english;
  }
  
  // Common UI strings
  static String settings(bool isChinese) => translate('Settings', '设置', isChinese);
  static String voiceRecognition(bool isChinese) => translate('Voice Recognition', '语音识别', isChinese);
  static String medicationDatabase(bool isChinese) => translate('Medication Database', '药物数据库', isChinese);
  static String notepad(bool isChinese) => translate('Notepad', '记事本', isChinese);
  static String history(bool isChinese) => translate('History', '历史记录', isChinese);
  static String darkMode(bool isChinese) => translate('Dark Mode', '深色模式', isChinese);
  static String language(bool isChinese) => translate('Language', '语言', isChinese);
  static String about(bool isChinese) => translate('About', '关于', isChinese);
  static String purpose(bool isChinese) => translate('Purpose', '目的', isChinese);
  static String createdBy(bool isChinese) => translate('Created by', '创建者', isChinese);
  static String toHelpPeople(bool isChinese) => translate('To help people', '帮助人们', isChinese);
  static String home(bool isChinese) => translate('Home', '首页', isChinese);
  static String transcript(bool isChinese) => translate('Transcript', '转录', isChinese);
  static String recentTranscript(bool isChinese) => translate('Recent Transcript', '最近转录', isChinese);
  static String recognizedMedications(bool isChinese) => translate('Recognized Medications', '已识别药物', isChinese);
  static String noMedicationsRecognized(bool isChinese) => translate('No medications recognized yet', '尚未识别药物', isChinese);
  static String english(bool isChinese) => translate('English', '英语', isChinese);
  static String chinese(bool isChinese) => translate('Chinese', '中文', isChinese);
  static String tcm(bool isChinese) => translate('TCM', '中医', isChinese);
  static String search(bool isChinese) => translate('Search', '搜索', isChinese);
  static String searchMedications(bool isChinese) => translate('Search Medications', '搜索药物', isChinese);
  static String medicationDetails(bool isChinese) => translate('Medication Details', '药物详情', isChinese);
  static String notes(bool isChinese) => translate('Notes', '笔记', isChinese);
  static String deleteSession(bool isChinese) => translate('Delete Session', '删除会话', isChinese);
  static String deleteNote(bool isChinese) => translate('Delete Note', '删除笔记', isChinese);
  static String areYouSureDelete(bool isChinese) => translate('Are you sure you want to delete this?', '您确定要删除吗？', isChinese);
  static String yes(bool isChinese) => translate('Yes', '是', isChinese);
  static String no(bool isChinese) => translate('No', '否', isChinese);
  static String errorDeletingSession(bool isChinese) => translate('Error deleting session', '删除会话时出错', isChinese);
  static String errorDeletingNote(bool isChinese) => translate('Error deleting note', '删除笔记时出错', isChinese);
  static String uses(bool isChinese) => translate('Uses', '用途', isChinese);
  static String sideEffects(bool isChinese) => translate('Side Effects', '副作用', isChinese);
  static String theme(bool isChinese) => translate('Theme', '主题', isChinese);
  
  // TCM Education strings
  static String tcmEducation(bool isChinese) => translate('TCM Education', '中医教育', isChinese);
  static String overview(bool isChinese) => translate('Overview', '概览', isChinese);
}

class MedbridgeApp extends StatefulWidget {
  const MedbridgeApp({super.key});

  @override
  State<MedbridgeApp> createState() => _MedbridgeAppState();
}

class _MedbridgeAppState extends State<MedbridgeApp> {
  final ThemeStorage _themeStorage = ThemeStorage();
  final LanguageStorage _languageStorage = LanguageStorage();
  bool _isDarkMode = true;
  bool _isAppChinese = false; // App-wide language setting

  @override
  void initState() {
    super.initState();
    _loadTheme();
    _loadLanguage();
  }

  Future<void> _loadTheme() async {
    final isDarkMode = await _themeStorage.loadDarkMode();
    setState(() {
      _isDarkMode = isDarkMode;
    });
  }

  Future<void> _loadLanguage() async {
    final isChinese = await _languageStorage.loadAppLanguage();
    setState(() {
      _isAppChinese = isChinese;
    });
  }

  void _updateTheme(bool isDarkMode) {
    setState(() {
      _isDarkMode = isDarkMode;
    });
    _themeStorage.saveDarkMode(isDarkMode);
  }

  void _updateLanguage(bool isChinese) {
    setState(() {
      _isAppChinese = isChinese;
    });
    _languageStorage.saveAppLanguage(isChinese);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Medbridge',
      theme: _isDarkMode ? _darkTheme : _lightTheme,
      home: MedbridgeHomePage(
        onThemeChanged: _updateTheme,
        appLanguage: _isAppChinese,
        onLanguageChanged: _updateLanguage,
      ),
    );
  }

  static final ThemeData _darkTheme = ThemeData(
    colorScheme: ColorScheme.dark(
      primary: Colors.blue,
      secondary: Colors.cyan,
      surface: const Color(0xFF1E1E1E),
      error: Colors.red,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.white,
      onError: Colors.white,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: const Color(0xFF121212),
  );

  static final ThemeData _lightTheme = ThemeData(
    colorScheme: ColorScheme.light(
      primary: Colors.blue,
      secondary: Colors.cyan,
      surface: Colors.white,
      error: Colors.red,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: Colors.black,
      onError: Colors.white,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.white,
  );
}

class MedbridgeHomePage extends StatefulWidget {
  final Function(bool)? onThemeChanged;
  final bool appLanguage;
  final Function(bool)? onLanguageChanged;
  
  const MedbridgeHomePage({
    super.key, 
    this.onThemeChanged,
    this.appLanguage = false,
    this.onLanguageChanged,
  });

  @override
  State<MedbridgeHomePage> createState() => _MedbridgeHomePageState();
}

class _MedbridgeHomePageState extends State<MedbridgeHomePage> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final GoogleTranslator _translator = GoogleTranslator();
  bool _isListening = false;
  bool _speechInitialized = false; // Track if speech recognition has been initialized
  bool _isRestarting = false; // Prevent multiple simultaneous restart attempts
  List<Map<String, String>> _recognizedMedications = [];
  bool _medicationsAppended = false; // Track if medications have been appended for current session
  final TranscriptStorage _transcriptStorage = TranscriptStorage();
  bool _showTranscript = false; // Toggle for showing transcript section
  String _currentTranscript = ''; // Current transcript text for real-time display
  String _currentTranscriptZh = ''; // Chinese translation of current transcript
  String _partialTranscript = ''; // Partial results that haven't been finalized yet
  String _partialTranscriptZh = ''; // Chinese translation of partial transcript
  
  // Medication database for recognition
  static final Map<String, String> _medicationDatabase = {
    'acarbose': '阿卡波糖',
    'acetaminophen': '对乙酰氨基酚',
    'acyclovir': '阿昔洛韦',
    'albuterol': '沙丁胺醇',
    'alendronate': '阿仑膦酸钠',
    'allopurinol': '别嘌醇',
    'alprazolam': '阿普唑仑',
    'amlodipine': '氨氯地平',
    'amoxicillin': '阿莫西林',
    'amoxicillin clavulanate': '阿莫西林/克拉维酸',
    'amoxicillin-clavulanate': '阿莫西林/克拉维酸',
    'amoxicillin_clavulanate': '阿莫西林/克拉维酸',
    'apixaban': '阿哌沙班',
    'aripiprazole': '阿立哌唑',
    'aspirin': '阿司匹林',
    'atenolol': '阿替洛尔',
    'atorvastatin': '阿托伐他汀',
    'azithromycin': '阿奇霉素',
    'baclofen': '巴氯芬',
    'bisoprolol': '比索洛尔',
    'budesonide': '布地奈德',
    'bumetanide': '布美他尼',
    'bupropion': '安非他酮',
    'buspirone': '丁螺环酮',
    'candesartan': '坎地沙坦',
    'captopril': '卡托普利',
    'carbamazepine': '卡马西平',
    'carvedilol': '卡维地洛',
    'cefdinir': '头孢地尼',
    'ceftriaxone': '头孢曲松',
    'cefuroxime': '头孢呋辛',
    'celecoxib': '塞来昔布',
    'cephalexin': '头孢氨苄',
    'cetirizine': '西替利嗪',
    'chlorthalidone': '氯噻酮',
    'ciprofloxacin': '环丙沙星',
    'citalopram': '西酞普兰',
    'clindamycin': '克林霉素',
    'clonazepam': '氯硝西泮',
    'clonidine': '可乐定',
    'clopidogrel': '氯吡格雷',
    'colchicine': '秋水仙碱',
    'cyclobenzaprine': '环苯扎林',
    'dabigatran': '达比加群',
    'dapagliflozin': '达格列净',
    'diclofenac': '双氯芬酸',
    'diltiazem': '地尔硫䓬',
    'diphenhydramine': '苯海拉明',
    'doxazosin': '多沙唑嗪',
    'doxycycline': '多西环素',
    'duloxetine': '度洛西汀',
    'empagliflozin': '恩格列净',
    'enalapril': '依那普利',
    'enoxaparin': '依诺肝素',
    'eplerenone': '依普利酮',
    'escitalopram': '艾司西酞普兰',
    'ezetimibe': '依折麦布',
    'famotidine': '法莫替丁',
    'felodipine': '非洛地平',
    'fenofibrate': '非诺贝特',
    'fexofenadine': '非索非那定',
    'finasteride': '非那雄胺',
    'fluconazole': '氟康唑',
    'fluoxetine': '氟西汀',
    'fluticasone': '氟替卡松',
    'furosemide': '呋塞米',
    'gabapentin': '加巴喷丁',
    'glimepiride': '格列美脲',
    'glipizide': '格列吡嗪',
    'hydralazine': '肼屈嗪',
    'hydrochlorothiazide': '氢氯噻嗪',
    'hydroxychloroquine': '羟氯喹',
    'ibuprofen': '布洛芬',
    'indapamide': '吲达帕胺',
    'ipratropium': '异丙托溴铵',
    'irbesartan': '厄贝沙坦',
    'isosorbide mononitrate': '单硝酸异山梨酯',
    'isosorbide-mononitrate': '单硝酸异山梨酯',
    'isosorbide_mononitrate': '单硝酸异山梨酯',
    'labetalol': '拉贝洛尔',
    'lamotrigine': '拉莫三嗪',
    'lansoprazole': '兰索拉唑',
    'levetiracetam': '左乙拉西坦',
    'levofloxacin': '左氧氟沙星',
    'levothyroxine': '左甲状腺素',
    'linagliptin': '利格列汀',
    'liraglutide': '利拉鲁肽',
    'lisinopril': '赖诺普利',
    'lithium': '锂盐',
    'loperamide': '洛哌丁胺',
    'loratadine': '氯雷他定',
    'lorazepam': '劳拉西泮',
    'losartan': '氯沙坦',
    'meloxicam': '美洛昔康',
    'metformin': '二甲双胍',
    'methocarbamol': '美索卡巴莫',
    'methotrexate': '甲氨蝶呤',
    'metoclopramide': '甲氧氯普胺',
    'metoprolol': '美托洛尔',
    'mirtazapine': '米氮平',
    'montelukast': '孟鲁司特',
    'morphine': '吗啡',
    'naproxen': '萘普生',
    'nebivolol': '奈比洛尔',
    'nifedipine': '硝苯地平',
    'nitrofurantoin': '呋喃妥因',
    'nitroglycerin': '硝酸甘油',
    'olanzapine': '奥氮平',
    'olmesartan': '奥美沙坦',
    'omeprazole': '奥美拉唑',
    'ondansetron': '昂丹司琼',
    'oseltamivir': '奥司他韦',
    'oxybutynin': '奥昔布宁',
    'oxycodone': '羟考酮',
    'pantoprazole': '泮托拉唑',
    'paracetamol': '对乙酰氨基酚',
    'paroxetine': '帕罗西汀',
    'pioglitazone': '吡格列酮',
    'prasugrel': '普拉格雷',
    'pravastatin': '普伐他汀',
    'prazosin': '哌唑嗪',
    'prednisone': '泼尼松',
    'pregabalin': '普瑞巴林',
    'propranolol': '普萘洛尔',
    'quetiapine': '喹硫平',
    'rabeprazole': '雷贝拉唑',
    'ramipril': '雷米普利',
    'ranitidine': '雷尼替丁',
    'risperidone': '利培酮',
    'rivaroxaban': '利伐沙班',
    'rosuvastatin': '瑞舒伐他汀',
    'semaglutide': '司美格鲁肽',
    'sertraline': '舍曲林',
    'sildenafil': '西地那非',
    'simvastatin': '辛伐他汀',
    'sitagliptin': '西格列汀',
    'spironolactone': '螺内酯',
    'sumatriptan': '舒马曲坦',
    'tadalafil': '他达拉非',
    'tamsulosin': '坦索罗辛',
    'telmisartan': '替米沙坦',
    'terbinafine': '特比萘芬',
    'ticagrelor': '替格瑞洛',
    'tiotropium': '噻托溴铵',
    'topiramate': '托吡酯',
    'torsemide': '托拉塞米',
    'tramadol': '曲马多',
    'trazodone': '曲唑酮',
    'trimethoprim sulfamethoxazole': '甲氧苄啶/磺胺甲噁唑',
    'trimethoprim-sulfamethoxazole': '甲氧苄啶/磺胺甲噁唑',
    'trimethoprim_sulfamethoxazole': '甲氧苄啶/磺胺甲噁唑',
    'valacyclovir': '伐昔洛韦',
    'valproic acid': '丙戊酸',
    'valproic-acid': '丙戊酸',
    'valproic_acid': '丙戊酸',
    'valsartan': '缬沙坦',
    'venlafaxine': '文拉法辛',
    'verapamil': '维拉帕米',
    'warfarin': '华法林',
  };

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
    _loadCurrentTranscript();
  }

  Future<void> _loadCurrentTranscript() async {
    final transcript = await _transcriptStorage.loadTranscript();
    
    // Translate to Chinese if transcript toggle is enabled
    String transcriptZh = '';
    if (_showTranscript && transcript.trim().isNotEmpty) {
      try {
        final translation = await _translator.translate(
          transcript,
          from: 'en',
          to: 'zh-cn',
        );
        transcriptZh = translation.text;
      } catch (e) {
        debugPrint('Translation failed when loading transcript: $e');
      }
    }
    
    setState(() {
      _currentTranscript = transcript;
      _currentTranscriptZh = transcriptZh;
    });
  }

  Future<void> _initializeSpeech() async {
    bool available = await _speech.initialize(
      onError: (error) async {
        debugPrint('Speech recognition error: ${error.errorMsg}');
        // Automatically restart listening on timeout, client, or no_match errors to create continuous listening
        if ((error.errorMsg == 'error_speech_timeout' || error.errorMsg == 'error_client' || error.errorMsg == 'error_no_match') && _isListening && !_isRestarting) {
          debugPrint('${error.errorMsg} error detected, automatically restarting listening...');
          // Restart after a brief delay to let the client reset
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted && _isListening && !_isRestarting) {
              _restartListening();
            }
          });
          return;
        }
        if (mounted) {
          setState(() {
            _isListening = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Speech recognition error: ${error.errorMsg}')),
          );
        }
      },
      onStatus: (status) {
        debugPrint('Speech recognition status: $status');
        // Automatically restart on timeout status changes to maintain continuous listening
        // Never automatically stop - always restart if we're still supposed to be listening
        if ((status == 'done' || status == 'notListening') && _isListening && !_isRestarting) {
          // Check if this is likely a timeout (status changed while we're still listening)
          // Restart to maintain continuous listening
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted && _isListening) {
              if (!_isRestarting) {
                debugPrint('Status changed to $status while listening, restarting...');
                _restartListening();
              }
            }
          });
        }
      },
    );
    if (mounted) {
      setState(() {
        _speechInitialized = available;
      });
    }
    if (!available) {
      debugPrint('Speech recognition initialization failed - not available on this device');
    } else {
      debugPrint('Speech recognition initialized successfully');
    }
  }

  void _extractMedications(String text) {
    final lowerText = text.toLowerCase();
    final Set<String> foundMedications = {};
    
    // Use word boundaries for more accurate matching
    for (final entry in _medicationDatabase.entries) {
      // Create a regex pattern with word boundaries for exact word matching
      final pattern = RegExp(r'\b' + RegExp.escape(entry.key.toLowerCase()) + r'\b', caseSensitive: false);
      if (pattern.hasMatch(lowerText)) {
        foundMedications.add(entry.key);
      }
    }
    
    // Merge with existing medications, avoiding duplicates
    final existingEnglishNames = _recognizedMedications
        .map((m) => m['english']!.toLowerCase())
        .toSet();
    
    final newMedications = foundMedications
        .where((med) => !existingEnglishNames.contains(med))
        .map((med) {
          final capitalized = med[0].toUpperCase() + med.substring(1);
          return {
            'english': capitalized,
            'chinese': _medicationDatabase[med]!,
          };
        })
        .toList();
    
    if (newMedications.isNotEmpty) {
      setState(() {
        _recognizedMedications = [..._recognizedMedications, ...newMedications];
      });
    }
  }

  Future<void> _startListening() async {
    // First check if speech recognition is initialized
    if (!_speechInitialized) {
      debugPrint('Speech recognition not initialized, attempting to initialize...');
      final available = await _speech.initialize(
        onError: (error) async {
          debugPrint('Speech recognition error: ${error.errorMsg}');
          // Automatically restart listening on timeout or client errors to create continuous listening
          if ((error.errorMsg == 'error_speech_timeout' || error.errorMsg == 'error_client') && _isListening && !_isRestarting) {
            debugPrint('${error.errorMsg} error detected, automatically restarting listening...');
            // Restart after a brief delay to let the client reset
            Future.delayed(const Duration(milliseconds: 200), () {
              if (mounted && _isListening && !_isRestarting) {
                _restartListening();
              }
            });
            return;
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Speech recognition error: ${error.errorMsg}')),
            );
            setState(() {
              _isListening = false;
              _speechInitialized = false;
            });
          }
        },
        onStatus: (status) {
          debugPrint('Speech recognition status: $status');
          // Automatically restart on timeout status changes to maintain continuous listening
          // Never automatically stop - always restart if we're still supposed to be listening
          if ((status == 'done' || status == 'notListening') && _isListening && !_isRestarting) {
            // Check if this is likely a timeout (status changed while we're still listening)
            // Restart to maintain continuous listening
            Future.delayed(const Duration(milliseconds: 200), () {
              if (mounted && _isListening) {
                if (!_isRestarting) {
                  debugPrint('Status changed to $status while listening, restarting...');
                  _restartListening();
                }
              }
            });
          }
        },
      );
      if (!available) {
        debugPrint('Speech recognition initialization failed');
        if (mounted) {
          setState(() {
            _speechInitialized = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Speech recognition is not available on this device.')),
          );
        }
        return;
      }
      if (mounted) {
        setState(() {
          _speechInitialized = true;
        });
      }
    }

    if (!_speech.isAvailable) {
      debugPrint('Speech recognition not available');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speech recognition is not available. Please check your device settings.')),
        );
      }
      return;
    }

    // Before moving transcript to history, append medications from previous session if they exist
    // and haven't been appended yet
    if (_recognizedMedications.isNotEmpty && !_medicationsAppended) {
      await _addMedicationTableToTranscript();
    }

    // Move current transcript to history if it exists
    final hadTranscript = await _transcriptStorage.moveCurrentToHistory();
    if (hadTranscript) {
      // Reload transcript page if it's open (optional, for future enhancement)
    }

    // Clear medications and reset flag for new session
    // Load current transcript for display
    final currentTranscript = await _transcriptStorage.loadTranscript();
    
    // Translate existing transcript if toggle is enabled
    String currentTranscriptZh = '';
    if (_showTranscript && currentTranscript.trim().isNotEmpty) {
      try {
        final translation = await _translator.translate(
          currentTranscript,
          from: 'en',
          to: 'zh-cn',
        );
        currentTranscriptZh = translation.text;
      } catch (e) {
        debugPrint('Translation failed when starting session: $e');
      }
    }
    
    setState(() {
      _isListening = true;
      _recognizedMedications = [];
      _medicationsAppended = false;
      _currentTranscript = currentTranscript; // Update display transcript
      _currentTranscriptZh = currentTranscriptZh; // Update Chinese transcript
      _partialTranscript = ''; // Clear partial transcript
      _partialTranscriptZh = ''; // Clear partial Chinese transcript
    });

    try {
      await _speech.listen(
        onResult: (result) async {
          // Extract medications from both partial and final results for real-time display
          _extractMedications(result.recognizedWords);
          
          if (result.finalResult) {
            // Final result - append to transcript storage
            final existing = await _transcriptStorage.loadTranscript();
            final separator = existing.isNotEmpty ? ' ' : '';
            final newText = '$separator${result.recognizedWords}';
            await _transcriptStorage.appendToTranscript(newText);
            
            // Clear partial transcript and update current transcript
            final updated = await _transcriptStorage.loadTranscript();
            
            // Translate to Chinese if transcript toggle is enabled
            String updatedZh = _currentTranscriptZh;
            if (_showTranscript && result.recognizedWords.trim().isNotEmpty) {
              try {
                final translation = await _translator.translate(
                  result.recognizedWords,
                  from: 'en',
                  to: 'zh-cn',
                );
                updatedZh = _currentTranscriptZh.isNotEmpty
                    ? '$_currentTranscriptZh $separator${translation.text}'
                    : translation.text;
              } catch (e) {
                debugPrint('Translation failed: $e');
                // Keep existing translation on error
              }
            }
            
            if (mounted) {
              setState(() {
                _partialTranscript = '';
                _partialTranscriptZh = '';
                _currentTranscript = updated;
                _currentTranscriptZh = updatedZh;
              });
            }
          } else {
            // Partial result - update partial transcript for real-time display
            // Translate partial result if transcript toggle is enabled
            String partialZh = '';
            if (_showTranscript && result.recognizedWords.trim().isNotEmpty) {
              try {
                final translation = await _translator.translate(
                  result.recognizedWords,
                  from: 'en',
                  to: 'zh-cn',
                );
                partialZh = translation.text;
              } catch (e) {
                debugPrint('Translation failed for partial result: $e');
              }
            }
            
            if (mounted) {
              setState(() {
                _partialTranscript = result.recognizedWords;
                _partialTranscriptZh = partialZh;
              });
            }
          }
        },
        localeId: 'en_US',
        listenMode: stt.ListenMode.dictation, // Changed from confirmation to dictation for better accuracy
        partialResults: true, // Enable partial results for better real-time recognition
        cancelOnError: false,
        onSoundLevelChange: (level) {
          // Optional: Could be used for visual feedback
        },
      );
    } catch (e) {
      debugPrint('Error starting speech recognition: $e');
      if (mounted) {
        setState(() {
          _isListening = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start speech recognition: $e')),
        );
      }
    }
  }

  Future<void> _restartListening() async {
    // Quick restart method for continuous listening - doesn't reset session
    if (!_isListening || !_speechInitialized || _isRestarting) {
      return;
    }
    
    // Set flag to prevent multiple simultaneous restart attempts
    setState(() {
      _isRestarting = true;
    });
    
    try {
      // Stop current session if it's still active
      try {
        await _speech.stop();
        // Wait a bit for the client to fully reset before restarting
        await Future.delayed(const Duration(milliseconds: 150));
      } catch (e) {
        // Ignore errors when stopping, but still wait
        await Future.delayed(const Duration(milliseconds: 150));
      }
      
      // Check if we should still be listening before restarting
      if (!_isListening || !mounted) {
        setState(() {
          _isRestarting = false;
        });
        return;
      }
      
      // Restart listening without resetting session
      await _speech.listen(
        onResult: (result) async {
          // Extract medications from both partial and final results for real-time display
          _extractMedications(result.recognizedWords);
          
          if (result.finalResult) {
            // Final result - append to transcript storage
            final existing = await _transcriptStorage.loadTranscript();
            final separator = existing.isNotEmpty ? ' ' : '';
            final newText = '$separator${result.recognizedWords}';
            await _transcriptStorage.appendToTranscript(newText);
            
            // Clear partial transcript and update current transcript
            final updated = await _transcriptStorage.loadTranscript();
            
            // Translate to Chinese if transcript toggle is enabled
            String updatedZh = _currentTranscriptZh;
            if (_showTranscript && result.recognizedWords.trim().isNotEmpty) {
              try {
                final translation = await _translator.translate(
                  result.recognizedWords,
                  from: 'en',
                  to: 'zh-cn',
                );
                updatedZh = _currentTranscriptZh.isNotEmpty
                    ? '$_currentTranscriptZh $separator${translation.text}'
                    : translation.text;
              } catch (e) {
                debugPrint('Translation failed: $e');
                // Keep existing translation on error
              }
            }
            
            if (mounted) {
              setState(() {
                _partialTranscript = '';
                _partialTranscriptZh = '';
                _currentTranscript = updated;
                _currentTranscriptZh = updatedZh;
              });
            }
          } else {
            // Partial result - update partial transcript for real-time display
            // Translate partial result if transcript toggle is enabled
            String partialZh = '';
            if (_showTranscript && result.recognizedWords.trim().isNotEmpty) {
              try {
                final translation = await _translator.translate(
                  result.recognizedWords,
                  from: 'en',
                  to: 'zh-cn',
                );
                partialZh = translation.text;
              } catch (e) {
                debugPrint('Translation failed for partial result: $e');
              }
            }
            
            if (mounted) {
              setState(() {
                _partialTranscript = result.recognizedWords;
                _partialTranscriptZh = partialZh;
              });
            }
          }
        },
        localeId: 'en_US',
        listenMode: stt.ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
        onSoundLevelChange: (level) {
          // Optional: Could be used for visual feedback
        },
      );
      
      // Reset restart flag on successful restart
      if (mounted) {
        setState(() {
          _isRestarting = false;
        });
      }
    } catch (e) {
      debugPrint('Error restarting speech recognition: $e');
      // Reset flag even on error
      if (mounted) {
        setState(() {
          _isRestarting = false;
        });
      }
      // If restart fails, try again after a longer delay
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && _isListening && !_isRestarting) {
          _restartListening();
        }
      });
    }
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    
    setState(() {
      _isListening = false;
      _isRestarting = false; // Reset restart flag when manually stopping
    });
    
    // Add medication table to transcript when recording stops
    if (_recognizedMedications.isNotEmpty && !_medicationsAppended) {
      await _addMedicationTableToTranscript();
      setState(() {
        _medicationsAppended = true;
      });
      // Don't clear medications here - keep them for display until new session starts
    }
  }

  Future<void> _addMedicationTableToTranscript() async {
    if (_recognizedMedications.isEmpty) return;
    
    // Store medications as JSON for structured display
    final medicationsJson = json.encode(_recognizedMedications);
    final buffer = StringBuffer();
    buffer.writeln('\n<MEDICATIONS_START>');
    buffer.writeln(medicationsJson);
    buffer.writeln('</MEDICATIONS_END>\n');
    
    await _transcriptStorage.appendToTranscript(buffer.toString());
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  String _getLastLines(String text, int numLines) {
    if (text.isEmpty) return '';
    final lines = text.split('\n');
    final lastLines = lines.length > numLines 
        ? lines.sublist(lines.length - numLines) 
        : lines;
    return lastLines.join('\n');
  }

  String _getDisplayTranscript() {
    // If transcript toggle is enabled, show Chinese translation
    if (_showTranscript) {
      // Combine finalized Chinese transcript with partial Chinese results
      final fullTextZh = _currentTranscriptZh.isNotEmpty && _partialTranscriptZh.isNotEmpty
          ? '$_currentTranscriptZh $_partialTranscriptZh'
          : _currentTranscriptZh.isNotEmpty
              ? _currentTranscriptZh
              : _partialTranscriptZh;
      
      // Remove medication markers for the small transcript display
      final medicationStartPattern = RegExp(r'<MEDICATIONS_START>.*?</MEDICATIONS_END>', dotAll: true);
      return fullTextZh.replaceAll(medicationStartPattern, '').trim();
    }
    
    // Otherwise show English
    // Combine finalized transcript with partial results
    final fullText = _currentTranscript.isNotEmpty && _partialTranscript.isNotEmpty
        ? '$_currentTranscript $_partialTranscript'
        : _currentTranscript.isNotEmpty
            ? _currentTranscript
            : _partialTranscript;
    
    // Remove medication markers for the small transcript display
    final medicationStartPattern = RegExp(r'<MEDICATIONS_START>.*?</MEDICATIONS_END>', dotAll: true);
    return fullText.replaceAll(medicationStartPattern, '').trim();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.voiceRecognition(widget.appLanguage)),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppTranslations.transcript(widget.appLanguage)),
                Switch(
                  value: _showTranscript,
                  onChanged: (value) async {
                    setState(() {
                      _showTranscript = value;
                    });
                    if (value) {
                      await _loadCurrentTranscript();
                    } else {
                      // Clear Chinese translation when toggle is off
                      setState(() {
                        _currentTranscriptZh = '';
                        _partialTranscriptZh = '';
                      });
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top section - Large play/stop button
            Flexible(
              flex: 2,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(40, 20, 40, 40),
                child: Center(
                  child: GestureDetector(
                    onTap: () {
                      debugPrint('Play button tapped, isListening: $_isListening');
                      if (_isListening) {
                        _stopListening();
                      } else {
                        _startListening();
                      }
                    },
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        width: 140,
                        height: 140,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.transparent,
                        ),
                        child: Icon(
                          _isListening ? Icons.stop_circle : Icons.play_circle_filled,
                          size: 120,
                          color: _isListening ? Colors.red : Colors.blue,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            
            // Recent Transcript button
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const TranscriptPage(),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark 
                          ? Theme.of(context).colorScheme.surface
                          : Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.grey.withOpacity(0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.description,
                          color: Colors.blue[400],
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppTranslations.recentTranscript(widget.appLanguage),
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            
            // Transcript section (shown when toggle is on) - below Recent Transcript button
            if (_showTranscript) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppTranslations.transcript(widget.appLanguage),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark 
                            ? Colors.white 
                            : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 100, // Fixed height - no expansion
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? const Color(0xFF1E1E1E) 
                              : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey.withOpacity(0.3),
                          ),
                        ),
                        child: _getDisplayTranscript().isEmpty
                            ? Text(
                                AppTranslations.transcript(widget.appLanguage),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Theme.of(context).brightness == Brightness.dark 
                                      ? Colors.grey[400] 
                                      : Colors.grey[600],
                                ),
                              )
                            : SingleChildScrollView(
                                reverse: true,
                                child: Text(
                                  _getLastLines(_getDisplayTranscript(), 10),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Theme.of(context).brightness == Brightness.dark 
                                        ? Colors.white 
                                        : Colors.black,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            // Bottom section - Medication list
            Flexible(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Medications header
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                      child: Text(
                        AppTranslations.recognizedMedications(widget.appLanguage),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? Colors.white 
                              : Colors.black,
                        ),
                      ),
                    ),
                    
                    // Medication table
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? const Color(0xFF1E1E1E) 
                              : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: _recognizedMedications.isEmpty
                            ? Center(
                                child: Text(
                                  AppTranslations.noMedicationsRecognized(widget.appLanguage),
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 16,
                                  ),
                                ),
                              )
                            : SingleChildScrollView(
                                child: Table(
                                  columnWidths: const {
                                    0: FlexColumnWidth(1),
                                    1: FlexColumnWidth(1),
                                  },
                                  children: [
                                    // Header row
                                    TableRow(
                                      decoration: BoxDecoration(
                                        color: Colors.grey.withOpacity(0.2),
                                        borderRadius: const BorderRadius.only(
                                          topLeft: Radius.circular(8),
                                          topRight: Radius.circular(8),
                                        ),
                                      ),
                                      children: [
                                        TableCell(
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Text(
                                              AppTranslations.english(widget.appLanguage),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Theme.of(context).brightness == Brightness.dark 
                                                    ? Colors.white 
                                                    : Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                        TableCell(
                                          child: Padding(
                                            padding: const EdgeInsets.all(12),
                                            child: Text(
                                              AppTranslations.chinese(widget.appLanguage),
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: Theme.of(context).brightness == Brightness.dark 
                                                    ? Colors.white 
                                                    : Colors.black,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Medication rows
                                    ..._recognizedMedications.map((med) {
                                      return TableRow(
                                        children: [
                                          TableCell(
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                med['english']!,
                                                style: TextStyle(
                                                  color: Theme.of(context).brightness == Brightness.dark 
                                                      ? Colors.white 
                                                      : Colors.black,
                                                ),
                                              ),
                                            ),
                                          ),
                                          TableCell(
                                            child: Padding(
                                              padding: const EdgeInsets.all(12),
                                              child: Text(
                                                med['chinese']!,
                                                style: TextStyle(
                                                  color: Theme.of(context).brightness == Brightness.dark 
                                                      ? Colors.white 
                                                      : Colors.black,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      );
                                    }),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            
            // Home button at the bottom
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                      MaterialPageRoute(
                      builder: (context) => HomePage(
                        onThemeChanged: widget.onThemeChanged,
                        appLanguage: widget.appLanguage,
                        onLanguageChanged: widget.onLanguageChanged,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.home),
                label: Text(AppTranslations.home(widget.appLanguage)),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                  minimumSize: const Size(double.infinity, 48),
                  backgroundColor: Theme.of(context).brightness == Brightness.dark 
                      ? null 
                      : Colors.white,
                  foregroundColor: Theme.of(context).brightness == Brightness.dark 
                      ? null 
                      : Colors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  final Function(bool)? onThemeChanged;
  final bool appLanguage;
  final Function(bool)? onLanguageChanged;
  
  const HomePage({
    super.key, 
    this.onThemeChanged,
    this.appLanguage = false,
    this.onLanguageChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.translate('Home', '首页', appLanguage)),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Voice Recognition button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.mic, size: 28),
                  label: Text(
                    AppTranslations.voiceRecognition(appLanguage),
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.black,
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Settings button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SettingsPage(
                          onThemeChanged: onThemeChanged,
                          appLanguage: appLanguage,
                          onLanguageChanged: onLanguageChanged,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.settings, size: 28),
                  label: Text(
                    AppTranslations.settings(appLanguage),
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.black,
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // History button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => HistoryPage(appLanguage: appLanguage),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history, size: 28),
                  label: Text(
                    AppTranslations.history(appLanguage),
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.black,
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // TCM button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => TCMSymptomsPage(appLanguage: appLanguage),
                      ),
                    );
                  },
                  icon: const Icon(Icons.local_hospital, size: 28),
                  label: Text(
                    AppTranslations.tcm(appLanguage),
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.black,
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Search button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SearchPage(appLanguage: appLanguage),
                      ),
                    );
                  },
                  icon: const Icon(Icons.search, size: 28),
                  label: Text(
                    AppTranslations.search(appLanguage),
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.black,
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Notes button
              SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => NotepadPage(appLanguage: appLanguage),
                      ),
                    );
                  },
                  icon: const Icon(Icons.note, size: 28),
                  label: Text(
                    AppTranslations.notes(appLanguage),
                    style: const TextStyle(fontSize: 18),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? null 
                        : Colors.black,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  final bool appLanguage;
  
  const SearchPage({super.key, this.appLanguage = false});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

/// Grouped medication data structure for ingredient-level abstraction
class GroupedMedication {
  final MedicationResult ingredient; // The ingredient-level medication
  final List<MedicationResult> formulations; // Dose/form variants
  final List<MedicationResult> combinations; // Combination products

  GroupedMedication({
    required this.ingredient,
    List<MedicationResult>? formulations,
    List<MedicationResult>? combinations,
  })  : formulations = formulations ?? [],
        combinations = combinations ?? [];
  
  bool get hasVariants => formulations.isNotEmpty || combinations.isNotEmpty;
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  final RxNormApiClient _rxnormClient = RxNormApiClient();
  final MedlinePlusApiClient _medlinePlusClient = MedlinePlusApiClient();
  final OpenFdaApiClient _openFdaClient = OpenFdaApiClient();
  List<GroupedMedication> _groupedMedications = [];
  List<RxNormMedication> _rxnormResults = [];
  Map<String, bool> _expandedSections = {}; // Track expanded state for each ingredient
  bool _isLoading = false;
  bool _isRxNormLoading = false;
  String? _rxnormError;
  Timer? _debounceTimer;
  bool _rxnormSectionExpanded = false; // Track RxNorm section expansion
  bool _hasRxNormSearchAttempted = false; // Track if we've attempted a search (to show section even with 0 results)

  @override
  void initState() {
    super.initState();
    _loadAllMedications();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    // Cancel previous timer
    _debounceTimer?.cancel();
    
    // Perform local search immediately
    _filterMedications();
    
    final query = _searchController.text.trim();
    
    // Trigger RxNorm search if query is >= 3 characters after a pause
    if (query.length >= 3) {
      _debounceTimer = Timer(const Duration(milliseconds: 500), () {
        _searchRxNorm(query);
      });
    } else {
      // Clear RxNorm results if query is too short
      setState(() {
        _rxnormResults = [];
        _rxnormError = null;
        _rxnormSectionExpanded = false;
        _hasRxNormSearchAttempted = false;
      });
    }
  }

  /// Group medications by ingredient, showing only ingredient-level entries at top level
  List<GroupedMedication> _groupByIngredient(List<MedicationResult> medications) {
    debugPrint('Grouping ${medications.length} medications...');
    final Map<String, GroupedMedication> groups = {};
    
    for (final med in medications) {
      // Get the ingredient key for grouping - use ingredientName if available, otherwise use normalized nameEn
      final ingredientKey = (med.ingredientName ?? med.nameEn.toLowerCase().trim());
      
      // Determine if this is ingredient-level, formulation, or combination
      // If formulationType is null or empty, treat as ingredient (for backwards compatibility)
      final isIngredientLevel = med.formulationType == null || 
                                med.formulationType == '' || 
                                med.formulationType == 'ingredient';
      final isFormulation = med.formulationType == 'formulation';
      final isCombination = med.formulationType == 'combination';
      
      if (isIngredientLevel) {
        // This is an ingredient-level medication - it goes at the top level
        if (!groups.containsKey(ingredientKey)) {
          // No group exists yet - create one with this medication
          groups[ingredientKey] = GroupedMedication(ingredient: med);
          debugPrint('Added ingredient-level medication: ${med.nameEn} (curated: ${med.hasCuratedContent})');
        } else {
          // Group already exists - prefer curated version if available
          final existingIngredient = groups[ingredientKey]!.ingredient;
          if (med.hasCuratedContent && !existingIngredient.hasCuratedContent) {
            // Replace with curated version
            groups[ingredientKey] = GroupedMedication(
              ingredient: med,
              formulations: groups[ingredientKey]!.formulations,
              combinations: groups[ingredientKey]!.combinations,
            );
            debugPrint('Replaced with curated version: ${med.nameEn}');
          } else if (!med.hasCuratedContent && existingIngredient.hasCuratedContent) {
            // Keep the existing curated version - don't replace with non-curated
            debugPrint('Keeping curated version, skipping non-curated: ${med.nameEn}');
          } else {
            // Both have same curated status - keep the first one
            // This ensures RxNorm-only meds are still shown when no curated version exists
            debugPrint('Duplicate ingredient key with same curated status, keeping first: ${med.nameEn}');
          }
        }
      } else if (isFormulation) {
        // This is a formulation variant - add to formulations list
        if (!groups.containsKey(ingredientKey)) {
          // Create placeholder ingredient entry
          groups[ingredientKey] = GroupedMedication(
            ingredient: MedicationResult(
              id: 'placeholder_${med.id}',
              nameEn: med.ingredientName ?? med.nameEn,
              nameZh: med.nameZh,
              uses: med.uses,
              sideEffects: med.sideEffects,
              hasCuratedContent: false,
              ingredientName: med.ingredientName,
              formulationType: 'ingredient',
            ),
          );
          debugPrint('Created placeholder for formulation: ${med.nameEn}');
        }
        groups[ingredientKey]!.formulations.add(med);
      } else if (isCombination) {
        // This is a combination product - add to combinations list
        if (!groups.containsKey(ingredientKey)) {
          // For combinations, use the med itself as the ingredient entry
          groups[ingredientKey] = GroupedMedication(ingredient: med);
          debugPrint('Added combination as ingredient: ${med.nameEn}');
        } else {
          groups[ingredientKey]!.combinations.add(med);
        }
      }
    }
    
    debugPrint('Created ${groups.length} groups from ${medications.length} medications');
    
    // Sort groups alphabetically by ingredient name, with curated content first
    final sortedGroups = groups.values.toList()
      ..sort((a, b) {
        // First sort by curated content (curated first)
        if (a.ingredient.hasCuratedContent != b.ingredient.hasCuratedContent) {
          return a.ingredient.hasCuratedContent ? -1 : 1;
        }
        // Then by name
        return a.ingredient.nameEn.compareTo(b.ingredient.nameEn);
      });
    
    debugPrint('Returning ${sortedGroups.length} grouped medications (${sortedGroups.where((g) => g.ingredient.hasCuratedContent).length} curated, ${sortedGroups.where((g) => !g.ingredient.hasCuratedContent).length} RxNorm-only)');
    
    return sortedGroups;
  }

  Future<void> _loadAllMedications() async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Ensure repository is initialized before use
      final repo = await getRepository();
      
      // Wait a bit for database to be fully ready (especially on web)
      await Future.delayed(const Duration(milliseconds: 100));
      
      // Load all medications by searching with empty query (returns all)
      final results = await repo.searchMedications(
        '',
        sortBy: MedicationSortBy.nameEn,
      );
      
      debugPrint('Loaded ${results.length} medications from database');
      debugPrint('Curated: ${results.where((r) => r.hasCuratedContent).length}, RxNorm-only: ${results.where((r) => !r.hasCuratedContent).length}');
      
      // If results are empty, wait a bit more and retry (database might still be initializing)
      if (results.isEmpty) {
        debugPrint('No medications found, waiting for database initialization...');
        await Future.delayed(const Duration(milliseconds: 500));
        final retryResults = await repo.searchMedications(
          '',
          sortBy: MedicationSortBy.nameEn,
        );
        debugPrint('Retry loaded ${retryResults.length} medications');
        setState(() {
          _groupedMedications = _groupByIngredient(retryResults);
          _isLoading = false;
        });
        if (retryResults.isEmpty) {
          debugPrint('Warning: Database appears to be empty after initialization');
        }
      } else {
        setState(() {
          _groupedMedications = _groupByIngredient(results);
          _isLoading = false;
        });
      }
    } catch (e, stackTrace) {
      debugPrint('Error loading medications: $e');
      debugPrint('Stack trace: $stackTrace');
      // Show error to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.appLanguage 
                  ? '加载药物时出错: $e'
                  : 'Error loading medications: $e',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() {
        _isLoading = false;
        _groupedMedications = []; // Clear results on error
      });
    }
  }

  Future<void> _filterMedications() async {
    final query = _searchController.text.trim();
    setState(() {
      _isLoading = true;
    });
    try {
      // Ensure repository is initialized before use
      final repo = await getRepository();
      final results = await repo.searchMedications(
        query,
        sortBy: MedicationSortBy.nameEn,
      );
      setState(() {
        _groupedMedications = _groupByIngredient(results);
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('Error searching medications: $e');
      debugPrint('Stack trace: $stackTrace');
      // Show error to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.appLanguage 
                  ? '搜索药物时出错: $e'
                  : 'Error searching medications: $e',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() {
        _isLoading = false;
        _groupedMedications = []; // Clear results on error
      });
    }
  }

  /// Search RxNorm API for medications
  Future<void> _searchRxNorm(String query) async {
    if (query.length < 3) {
      return;
    }

    setState(() {
      _isRxNormLoading = true;
      _rxnormError = null;
      _hasRxNormSearchAttempted = true; // Mark that we've attempted a search
      // Auto-expand section when starting search
      _rxnormSectionExpanded = true;
    });

    try {
      final results = await _rxnormClient.searchMedications(query);
      if (mounted) {
        setState(() {
          _rxnormResults = results;
          _isRxNormLoading = false;
          // Keep section expanded even if no results (so user can see the message)
          _rxnormSectionExpanded = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _rxnormError = e.toString();
          _isRxNormLoading = false;
          _rxnormResults = [];
          // Keep section expanded on error (so user can see the error message)
          _rxnormSectionExpanded = true;
        });
      }
    }
  }

  /// Check if a medication (by RxCUI) has details from MedlinePlus or OpenFDA
  Future<bool> _hasMedicationDetails(String rxcui) async {
    if (rxcui.isEmpty) {
      return false;
    }

    try {
      // Check both sources in parallel and use the first one that succeeds
      // Add timeout to avoid hanging
      final results = await Future.wait([
        _checkMedlinePlus(rxcui).timeout(
          const Duration(seconds: 3),
          onTimeout: () => false,
        ),
        _checkOpenFDA(rxcui).timeout(
          const Duration(seconds: 3),
          onTimeout: () => false,
        ),
      ]);

      // Return true if at least one source has details
      return results[0] || results[1];
    } catch (e) {
      debugPrint('Error checking medication details for RxCUI $rxcui: $e');
      // On error, assume no details (conservative approach)
      return false;
    }
  }

  /// Check MedlinePlus for medication details
  Future<bool> _checkMedlinePlus(String rxcui) async {
    try {
      final MedlinePlusMedicationInfo? medlineInfo =
          await _medlinePlusClient.fetchMedicationInfoByRxcui(rxcui);

      final hasMedlineUses =
          medlineInfo?.uses != null && medlineInfo!.uses!.trim().isNotEmpty;
      final hasMedlineSideEffects = medlineInfo?.sideEffects != null &&
          medlineInfo!.sideEffects!.trim().isNotEmpty;

      return hasMedlineUses || hasMedlineSideEffects;
    } catch (e) {
      debugPrint('MedlinePlus check failed for RxCUI $rxcui: $e');
      return false;
    }
  }

  /// Check OpenFDA for medication details
  Future<bool> _checkOpenFDA(String rxcui) async {
    try {
      final OpenFdaMedicationInfo? fdaInfo =
          await _openFdaClient.fetchMedicationInfo(rxcui);

      final hasFdaUses =
          fdaInfo?.uses != null && fdaInfo!.uses!.trim().isNotEmpty;
      final hasFdaSideEffects = fdaInfo?.sideEffects != null &&
          fdaInfo!.sideEffects!.trim().isNotEmpty;

      return hasFdaUses || hasFdaSideEffects;
    } catch (e) {
      debugPrint('OpenFDA check failed for RxCUI $rxcui: $e');
      return false;
    }
  }

  /// Navigate to RxNorm medication placeholder page
  void _navigateToRxNormMedication(RxNormMedication medication) {
    // Convert RxNorm medication to MedicationResult format for the placeholder page
    final medicationResult = MedicationResult(
      id: 'rxn_${medication.rxcui}',
      nameEn: medication.name,
      nameZh: medication.synonym ?? medication.name, // Use synonym as Chinese name if available
      uses: 'This medication information is from RxNorm. Please consult with a healthcare provider for specific uses and indications.',
      usesZh: '此药物信息来自RxNorm。请咨询医疗保健提供者以获取具体用途和适应症。',
      sideEffects: 'Consult a healthcare provider for detailed side effects information. Common side effects may include nausea, dizziness, or allergic reactions.',
      sideEffectsZh: '请咨询医疗保健提供者以获取详细的副作用信息。常见副作用可能包括恶心、头晕或过敏反应。',
      hasCuratedContent: false,
      rxcui: medication.rxcui,
      ingredientName: medication.name.toLowerCase().trim(),
      formulationType: 'ingredient',
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RxNormPlaceholderPage(
          medication: medicationResult,
          appLanguage: widget.appLanguage,
        ),
      ),
    );
  }

  /// Route to appropriate page based on medication type and curated content availability
  Future<void> _navigateToMedication(MedicationResult medication) async {
    final repo = await getRepository();
    
    // Check if this medication has curated content
    if (medication.hasCuratedContent) {
      // Route to curated Medbridge entry
      final curatedEntry = await repo.getMedicationById(medication.id);
      if (curatedEntry != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MedicationDetailPage(
              medicationId: medication.id,
              medicationName: medication.nameEn,
              appLanguage: widget.appLanguage,
            ),
          ),
        );
        return;
      }
    }
    
    // No curated content - show RxNorm placeholder
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RxNormPlaceholderPage(
          medication: medication,
          appLanguage: widget.appLanguage,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.searchMedications(widget.appLanguage)),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Large search box at the top
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: widget.appLanguage ? '搜索...' : 'Search...',
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  filled: true,
                  fillColor: Theme.of(context).brightness == Brightness.dark 
                      ? const Color(0xFF1E1E1E) 
                      : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Colors.grey.withOpacity(0.3),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Colors.grey.withOpacity(0.3),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Colors.blue,
                      width: 2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                ),
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white 
                      : Colors.black,
                  fontSize: 18,
                ),
              ),
            ),
            
            // Medication list with ingredient-level grouping
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _groupedMedications.isEmpty && 
                    !_hasRxNormSearchAttempted && 
                    _rxnormResults.isEmpty && 
                    _rxnormError == null && 
                    !_isRxNormLoading
                      ? Center(
                          child: Text(
                            widget.appLanguage ? '未找到药物' : 'No medications found',
                            style: TextStyle(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          itemCount: _groupedMedications.length + 
                                    (_hasRxNormSearchAttempted ? 1 : 0),
                          itemBuilder: (context, index) {
                            // Check if this is the RxNorm section (after all local medications)
                            if (index >= _groupedMedications.length) {
                              return _buildRxNormSection();
                            }
                            
                            final group = _groupedMedications[index];
                            final ingredientKey = group.ingredient.id;
                            final isExpanded = _expandedSections[ingredientKey] ?? false;
                            
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Main ingredient button
                                  SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                      onPressed: () => _navigateToMedication(group.ingredient),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          backgroundColor: Theme.of(context).brightness == Brightness.dark 
                              ? const Color(0xFF1E1E1E) 
                              : Colors.white,
                          foregroundColor: Theme.of(context).brightness == Brightness.dark 
                              ? Colors.white 
                              : Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(
                              color: Theme.of(context).brightness == Brightness.dark 
                                  ? Colors.grey.withOpacity(0.3) 
                                  : Colors.blue.withOpacity(0.2),
                            ),
                          ),
                        ),
                                      child: Row(
                                        children: [
                                          Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                                                widget.appLanguage ? group.ingredient.nameZh : group.ingredient.nameEn,
                            style: const TextStyle(
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                                          if (group.hasVariants)
                                            InkWell(
                                              onTap: () {
                                                setState(() {
                                                  _expandedSections[ingredientKey] = !isExpanded;
                                                });
                                              },
                                              child: Icon(
                                                isExpanded ? Icons.expand_less : Icons.expand_more,
                                                size: 20,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  
                                  // Expandable sections for variants
                                  if (group.hasVariants && isExpanded) ...[
                                    const SizedBox(height: 8),
                                    // Formulation variants
                                    if (group.formulations.isNotEmpty) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 16, bottom: 8),
                                        child: Text(
                                          widget.appLanguage ? '剂量/剂型变体' : 'Dose/Form Variants',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context).brightness == Brightness.dark
                                                ? Colors.grey[300]
                                                : Colors.grey[700],
                                          ),
                                        ),
                                      ),
                                      ...group.formulations.map((formulation) => Padding(
                                        padding: const EdgeInsets.only(left: 24, bottom: 8),
                                        child: SizedBox(
                                          width: double.infinity,
                                          child: OutlinedButton(
                                            onPressed: () => _navigateToMedication(formulation),
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 20,
                                                vertical: 12,
                                              ),
                                              side: BorderSide(
                                                color: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.grey.withOpacity(0.3)
                                                    : Colors.grey.withOpacity(0.5),
                                              ),
                                            ),
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                widget.appLanguage ? formulation.nameZh : formulation.nameEn,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )),
                                    ],
                                    
                                    // Combination products
                                    if (group.combinations.isNotEmpty) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
                                        child: Text(
                                          widget.appLanguage ? '复方产品' : 'Combination Products',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(context).brightness == Brightness.dark
                                                ? Colors.grey[300]
                                                : Colors.grey[700],
                                          ),
                                        ),
                                      ),
                                      ...group.combinations.map((combination) => Padding(
                                        padding: const EdgeInsets.only(left: 24, bottom: 8),
                                        child: SizedBox(
                                          width: double.infinity,
                                          child: OutlinedButton(
                                            onPressed: () => _navigateToMedication(combination),
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 20,
                                                vertical: 12,
                                              ),
                                              side: BorderSide(
                                                color: Theme.of(context).brightness == Brightness.dark
                                                    ? Colors.grey.withOpacity(0.3)
                                                    : Colors.grey.withOpacity(0.5),
                                              ),
                                            ),
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Text(
                                                widget.appLanguage ? combination.nameZh : combination.nameEn,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )),
                                    ],
                                  ],
                                ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Build the RxNorm online search results section
  Widget _buildRxNormSection() {
    return Padding(
      padding: const EdgeInsets.only(top: 24.0, bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // RxNorm section header (expandable)
          InkWell(
            onTap: () {
              setState(() {
                _rxnormSectionExpanded = !_rxnormSectionExpanded;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.blue.withOpacity(0.1)
                    : Colors.blue.withOpacity(0.05),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.blue.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud,
                    color: Colors.blue,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.appLanguage ? '在线 (RxNorm)' : 'Online (RxNorm)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.blue[200]
                            : Colors.blue[900],
                      ),
                    ),
                  ),
                  if (_isRxNormLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      _rxnormSectionExpanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.blue,
                    ),
                ],
              ),
            ),
          ),
          
          // RxNorm results content (expandable)
          if (_rxnormSectionExpanded) ...[
            const SizedBox(height: 12),
            if (_isRxNormLoading)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      widget.appLanguage ? '正在搜索...' : 'Searching...',
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.grey[400]
                            : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              )
            else if (_rxnormError != null)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.red.withOpacity(0.1)
                        : Colors.red.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.red.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.appLanguage
                              ? '搜索失败: $_rxnormError'
                              : 'Search failed: $_rxnormError',
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.red[200]
                                : Colors.red[900],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_rxnormResults.isEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
                child: Text(
                  widget.appLanguage
                      ? '未找到在线结果'
                      : 'No online results found',
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey[400]
                        : Colors.grey[600],
                  ),
                ),
              )
            else
              ..._rxnormResults.map((med) => Padding(
                padding: const EdgeInsets.only(left: 24, bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _navigateToRxNormMedication(med),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      side: BorderSide(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.blue.withOpacity(0.3)
                            : Colors.blue.withOpacity(0.5),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              med.name,
                              style: const TextStyle(
                                fontSize: 14,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (med.synonym != null && med.synonym != med.name)
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Text(
                                  med.synonym!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context).brightness == Brightness.dark
                                        ? Colors.grey[400]
                                        : Colors.grey[600],
                                    fontStyle: FontStyle.italic,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              )),
          ],
        ],
      ),
    );
  }
}

/// RxNorm placeholder page for medications without curated content
class RxNormPlaceholderPage extends StatefulWidget {
  final MedicationResult medication;
  final bool appLanguage;

  const RxNormPlaceholderPage({
    super.key,
    required this.medication,
    this.appLanguage = false,
  });

  @override
  State<RxNormPlaceholderPage> createState() => _RxNormPlaceholderPageState();
}

class _RxNormPlaceholderPageState extends State<RxNormPlaceholderPage> {
  bool _isChinese = true; // Default to Chinese like curated pages
  bool _isLoading = true;
  String? _uses;
  String? _sideEffects;
  String? _usesZh;
  String? _sideEffectsZh;
  bool _isTranslating = false;
  final MedlinePlusApiClient _medlinePlusClient = MedlinePlusApiClient();
  final OpenFdaApiClient _openFdaClient = OpenFdaApiClient();
  final GoogleTranslator _translator = GoogleTranslator();

  @override
  void initState() {
    super.initState();
    _fetchMedicationInfo();
  }

  Future<void> _fetchMedicationInfo() async {
    if (widget.medication.rxcui == null || widget.medication.rxcui!.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _uses = null;
          _sideEffects = null;
        });
      }
      return;
    }

    String? networkError;
    try {
      final rxcui = widget.medication.rxcui!;
      debugPrint('Fetching medication info from MedlinePlus for RXCUI: $rxcui');

      // 1) Primary: MedlinePlus by RxCUI
      MedlinePlusMedicationInfo? medlineInfo;
      try {
        medlineInfo = await _medlinePlusClient.fetchMedicationInfoByRxcui(rxcui);
      } catch (e) {
        debugPrint('MedlinePlus API error: $e');
        networkError = 'Failed to fetch from MedlinePlus';
      }

      String? uses = medlineInfo?.uses?.trim().isNotEmpty == true
          ? medlineInfo!.uses
          : null;
      String? sideEffects = medlineInfo?.sideEffects?.trim().isNotEmpty == true
          ? medlineInfo!.sideEffects
          : null;

      // 2) Always try OpenFDA to merge/complete data (even if MedlinePlus has partial data)
      // Merge: Use MedlinePlus if available, otherwise fall back to OpenFDA
      try {
        OpenFdaMedicationInfo? fdaInfo =
            await _openFdaClient.fetchMedicationInfo(rxcui);

        if (fdaInfo == null) {
          final fallbackName =
              widget.medication.ingredientName?.isNotEmpty == true
                  ? widget.medication.ingredientName!
                  : widget.medication.nameEn;
          debugPrint(
            'OpenFDA RXCUI lookup returned no data, '
            'falling back to name search: $fallbackName',
          );
          fdaInfo = await _openFdaClient.fetchMedicationInfoByName(
            fallbackName,
          );
        }

        // Merge data: prefer MedlinePlus Uses, but use OpenFDA if MedlinePlus missing
        if (fdaInfo != null) {
          if (uses == null || uses.trim().isEmpty) {
            uses = fdaInfo.uses?.trim().isNotEmpty == true
                ? fdaInfo.uses
                : null;
          }
          // Side effects: prefer OpenFDA (more detailed), but use MedlinePlus if OpenFDA missing
          if (sideEffects == null || sideEffects.trim().isEmpty) {
            sideEffects = fdaInfo.sideEffects?.trim().isNotEmpty == true
                ? fdaInfo.sideEffects
                : null;
          } else {
            // If both have side effects, prefer OpenFDA (more comprehensive)
            if (fdaInfo.sideEffects != null &&
                fdaInfo.sideEffects!.trim().isNotEmpty) {
              sideEffects = fdaInfo.sideEffects;
            }
          }
        }
      } catch (e) {
        debugPrint('OpenFDA API error: $e');
        if (networkError == null) {
          networkError = 'Failed to fetch from OpenFDA';
        } else {
          networkError = 'Failed to fetch from both sources';
        }
      }

      if (mounted) {
        setState(() {
          _uses = uses;
          _sideEffects = sideEffects;
          _isLoading = false;
        });

        // Translate to Chinese if we have content
        if (uses != null && uses.trim().isNotEmpty ||
            sideEffects != null && sideEffects.trim().isNotEmpty) {
          _translateContent();
        }

        // Show error feedback if there was a network error but no content found
        if (networkError != null &&
            (uses == null || uses.trim().isEmpty) &&
            (sideEffects == null || sideEffects.trim().isEmpty)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                networkError == 'Failed to fetch from both sources'
                    ? 'Network error: Unable to fetch medication information'
                    : networkError,
              ),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error fetching medication info: $e');
      if (mounted) {
        setState(() {
          _uses = null;
          _sideEffects = null;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Error loading medication information'),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  Future<void> _translateContent() async {
    if (_usesZh != null && _sideEffectsZh != null) {
      // Already translated
      return;
    }

    if (mounted) {
      setState(() {
        _isTranslating = true;
      });
    }

    try {
      // Translate Uses if available and not already translated
      if (_uses != null && _uses!.trim().isNotEmpty && _usesZh == null) {
        try {
          final usesZhResult =
              await _translator.translate(_uses!, from: 'en', to: 'zh-cn');
          if (mounted) {
            setState(() {
              _usesZh = usesZhResult.text;
            });
          }
        } catch (e) {
          debugPrint('Translation failed for uses: $e');
          // Keep English as fallback
        }
      }

      // Translate Side Effects if available and not already translated
      if (_sideEffects != null &&
          _sideEffects!.trim().isNotEmpty &&
          _sideEffectsZh == null) {
        try {
          final sideEffectsZhResult = await _translator.translate(
            _sideEffects!,
            from: 'en',
            to: 'zh-cn',
          );
          if (mounted) {
            setState(() {
              _sideEffectsZh = sideEffectsZhResult.text;
            });
          }
        } catch (e) {
          debugPrint('Translation failed for side effects: $e');
          // Keep English as fallback
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isTranslating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isChinese && widget.medication.nameZh.isNotEmpty
              ? widget.medication.nameZh
              : widget.medication.nameEn,
        ),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          // Language toggle (same as curated medication pages)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'EN',
                  style: TextStyle(
                    color: !_isChinese ? Colors.blue : Colors.grey,
                    fontWeight: !_isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                Switch(
                  value: _isChinese,
                  onChanged: (value) {
                    setState(() {
                      _isChinese = value;
                    });
                    // Translate if switching to Chinese and translations don't exist yet
                    if (value && _usesZh == null && _uses != null) {
                      _translateContent();
                    }
                  },
                ),
                Text(
                  '中文',
                  style: TextStyle(
                    color: _isChinese ? Colors.blue : Colors.grey,
                    fontWeight: _isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Medication name header
            Container(
              padding: const EdgeInsets.all(24.0),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Medication name (based on toggle)
                    Text(
                      _isChinese && widget.medication.nameZh.isNotEmpty
                          ? widget.medication.nameZh
                          : widget.medication.nameEn,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white
                            : Colors.black,
                      ),
                    ),
                    // Show alternate name if available
                    if (_isChinese && widget.medication.nameEn.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.medication.nameEn,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 18,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[300]
                              : Colors.grey[700],
                        ),
                      ),
                    ] else if (!_isChinese && widget.medication.nameZh.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        widget.medication.nameZh,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 18,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.grey[300]
                              : Colors.grey[700],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            
            // Uses + Side Effects content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: SizedBox(
                  width: double.infinity,
                  child: Builder(
                    builder: (context) {
                      final hasUses = _uses != null && _uses!.trim().isNotEmpty;
                      final hasSideEffects = _sideEffects != null &&
                          _sideEffects!.trim().isNotEmpty;
                      final hasAnyContent = hasUses || hasSideEffects;

                      if (_isLoading) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      // If neither MedlinePlus nor OpenFDA produced any Uses or Safety text,
                      // show a development-only "Create curated entry" prompt instead of
                      // the template-based placeholder content.
                      if (!hasAnyContent) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16.0),
                              margin: const EdgeInsets.only(bottom: 24.0),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? Colors.blueGrey.withOpacity(0.15)
                                    : Colors.blue.withOpacity(0.04),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.blue.withOpacity(0.3),
                                ),
                              ),
                              child: Text(
                                _isChinese
                                    ? '未从 MedlinePlus 或 OpenFDA 找到该药物的用途或安全信息。'
                                    : 'No Uses or Safety text was found for this medication from MedlinePlus or OpenFDA.',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.grey[200]
                                      : Colors.grey[800],
                                ),
                              ),
                            ),
                            if (!kReleaseMode)
                              ElevatedButton.icon(
                                onPressed: () {
                                  _showCreateCuratedEntryDialog(
                                    context,
                                    widget.medication.nameEn,
                                    widget.medication.rxcui,
                                  );
                                },
                                icon: const Icon(Icons.edit),
                                label: Text(
                                  _isChinese ? '创建人工整理条目（开发环境）' : 'Create curated entry (development)',
                                ),
                              )
                            else
                              Text(
                                _isChinese
                                    ? '内容不可用（正式版本中不提供人工整理入口）。'
                                    : 'Content not available (curated entry is disabled in release builds).',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontStyle: FontStyle.italic,
                                  color: Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? Colors.grey[400]
                                      : Colors.grey[700],
                                ),
                              ),
                          ],
                        );
                      }

                      // We have at least one of Uses or Side Effects from an external source.
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Development notice
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12.0),
                            margin: const EdgeInsets.only(bottom: 24.0),
                            decoration: BoxDecoration(
                              color:
                                  Theme.of(context).brightness == Brightness.dark
                                      ? Colors.orange.withOpacity(0.1)
                                      : Colors.orange.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.orange.withOpacity(0.3),
                              ),
                            ),
                            child: Text(
                              _isChinese
                                  ? '注意：此信息自动从外部数据源获取（未经过人工审核）。'
                                  : 'Note: This information is fetched from external sources and is not manually curated.',
                              style: TextStyle(
                                fontSize: 14,
                                fontStyle: FontStyle.italic,
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? Colors.orange[200]
                                    : Colors.orange[900],
                              ),
                            ),
                          ),

                          // Uses section
                          Text(
                            AppTranslations.uses(_isChinese),
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color:
                                  Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white
                                      : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _isTranslating && _isChinese
                              ? const Padding(
                                  padding: EdgeInsets.only(top: 8.0, bottom: 8.0),
                                  child: CircularProgressIndicator(),
                                )
                              : Text(
                                  hasUses
                                      ? (_isChinese && _usesZh != null
                                          ? _usesZh!
                                          : _uses!)
                                      : (_isChinese
                                          ? '用途信息不可用'
                                          : 'Uses information not available'),
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                                ),

                          const SizedBox(height: 32),

                          // Side Effects section
                          Text(
                            AppTranslations.sideEffects(_isChinese),
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color:
                                  Theme.of(context).brightness == Brightness.dark
                                      ? Colors.white
                                      : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _isTranslating && _isChinese
                              ? const Padding(
                                  padding: EdgeInsets.only(top: 8.0, bottom: 8.0),
                                  child: CircularProgressIndicator(),
                                )
                              : Text(
                                  hasSideEffects
                                      ? (_isChinese && _sideEffectsZh != null
                                          ? _sideEffectsZh!
                                          : _sideEffects!)
                                      : (_isChinese
                                          ? '副作用信息不可用'
                                          : 'Side effects information not available'),
                                  textAlign: TextAlign.left,
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Colors.black,
                                  ),
                                ),

                          // RxNorm info (if available) - moved below content
                          if (widget.medication.rxcui != null) ...[
                            const SizedBox(height: 32),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16.0),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? const Color(0xFF1E1E1E)
                                    : Colors.grey[50],
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.grey.withOpacity(0.3),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isChinese ? 'RxNorm 信息' : 'RxNorm Information',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? Colors.grey[300]
                                          : Colors.grey[700],
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'RXCUI: ${widget.medication.rxcui}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Development-only dialog for creating a curated medication entry when
/// no external Uses/Safety text is available.
void _showCreateCuratedEntryDialog(
  BuildContext context,
  String medicationName,
  String? rxcui,
) {
  showDialog(
    context: context,
    builder: (context) {
      return _CreateCuratedEntryDialog(
        medicationName: medicationName,
        rxcui: rxcui,
      );
    },
  );
}

class _CreateCuratedEntryDialog extends StatefulWidget {
  final String medicationName;
  final String? rxcui;

  const _CreateCuratedEntryDialog({
    required this.medicationName,
    this.rxcui,
  });

  @override
  State<_CreateCuratedEntryDialog> createState() =>
      _CreateCuratedEntryDialogState();
}

class _CreateCuratedEntryDialogState extends State<_CreateCuratedEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final _usesController = TextEditingController();
  final _sideEffectsController = TextEditingController();
  bool _isSaving = false;

  final GoogleTranslator _translator = GoogleTranslator();

  @override
  void initState() {
    super.initState();
    // Prefill medication name from RxNorm result
    _nameController = TextEditingController(text: widget.medicationName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usesController.dispose();
    _sideEffectsController.dispose();
    super.dispose();
  }

  Future<void> _saveCuratedEntry() async {
    if (!_formKey.currentState!.validate()) return;

    if (mounted) {
      setState(() {
        _isSaving = true;
      });
    }

    try {
      final nameEn = _nameController.text.trim();
      final usesEn = _usesController.text.trim();
      final sideEffectsEn = _sideEffectsController.text.trim();

      // Auto-translate to Chinese for use with the language toggle
      // Wrap each translation in try-catch and fall back to English if translation fails
      String nameZh = nameEn;
      try {
        final nameZhResult =
            await _translator.translate(nameEn, from: 'en', to: 'zh-cn');
        nameZh = nameZhResult.text;
      } catch (e) {
        debugPrint('Translation failed for medication name, using English: $e');
        // Keep English as fallback
      }

      String usesZh = usesEn;
      try {
        final usesZhResult =
            await _translator.translate(usesEn, from: 'en', to: 'zh-cn');
        usesZh = usesZhResult.text;
      } catch (e) {
        debugPrint('Translation failed for uses, using English: $e');
        // Keep English as fallback
      }

      String sideEffectsZh = sideEffectsEn;
      try {
        final sideEffectsZhResult = await _translator.translate(
          sideEffectsEn,
          from: 'en',
          to: 'zh-cn',
        );
        sideEffectsZh = sideEffectsZhResult.text;
      } catch (e) {
        debugPrint('Translation failed for side effects, using English: $e');
        // Keep English as fallback
      }

      final repo = await getRepository();
      await repo.addMedication(
        nameEn: nameEn,
        nameZh: nameZh,
        uses: usesEn,
        usesZh: usesZh,
        sideEffects: sideEffectsEn,
        sideEffectsZh: sideEffectsZh,
        rxcui: widget.rxcui, // Preserve RxCUI metadata
        // Mark as curated so it appears with the curated set by default
        hasCuratedContent: true,
      );

      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Curated medication entry created (development only).'),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error creating curated entry: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to create curated entry: ${e.toString()}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create curated medication entry'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Medication name (English)',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a medication name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _usesController,
                decoration: const InputDecoration(
                  labelText: 'Uses (English)',
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter Uses information';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _sideEffectsController,
                decoration: const InputDecoration(
                  labelText: 'Side effects (English)',
                ),
                maxLines: 3,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter Side Effects information';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveCuratedEntry,
          child: _isSaving
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

// Medication data structure
class MedicationData {
  final String chineseName;
  final String uses;
  final String usesChinese;
  final String sideEffects;
  final String sideEffectsChinese;

  const MedicationData({
    required this.chineseName,
    required this.uses,
    required this.usesChinese,
    required this.sideEffects,
    required this.sideEffectsChinese,
  });
}

class MedicationDetailPage extends StatefulWidget {
  final String medicationId;
  final String medicationName;
  final bool appLanguage;

  const MedicationDetailPage({
    super.key,
    required this.medicationId,
    required this.medicationName,
    this.appLanguage = false,
  });

  @override
  State<MedicationDetailPage> createState() => _MedicationDetailPageState();
}

class _MedicationDetailPageState extends State<MedicationDetailPage> {
  bool _isChinese = true;
  bool _isPlaying = false;
  FlutterTts flutterTts = FlutterTts();
  MedicationResult? _medicationData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeTts();
    _setupTtsCallbacks();
    _loadMedicationData();
  }

  Future<void> _loadMedicationData() async {
    try {
      // Ensure repository is initialized before use
      final repo = await getRepository();
      final data = await repo.getMedicationById(widget.medicationId);
      setState(() {
        _medicationData = data;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading medication data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    flutterTts.stop();
    super.dispose();
  }

  Future<void> _initializeTts() async {
    await flutterTts.setLanguage("zh-CN"); // Set default to Chinese
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setVolume(0.9); // Slightly lower volume to reduce static
    await flutterTts.setPitch(1.0);
    // Reduce static by ensuring proper audio handling
    await flutterTts.awaitSpeakCompletion(true);
  }

  void _setupTtsCallbacks() {
    flutterTts.setCompletionHandler(() {
      setState(() {
        _isPlaying = false;
      });
    });
  }

  Future<void> _speakMedicationName() async {
    // Speak the English name
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5); // Reset to slower rate for medication name
    final data = _medicationData;
    await flutterTts.speak(data?.nameEn ?? widget.medicationName);
  }

  Future<void> _togglePlayPause() async {
    if (_isPlaying) {
      await flutterTts.stop();
      setState(() {
        _isPlaying = false;
      });
    } else {
      setState(() {
        _isPlaying = true;
      });
      await _readFullEntry();
    }
  }

  Future<void> _readFullEntry() async {
    final data = _medicationData;
    if (data == null) return;

    // Set language based on current selection
    if (_isChinese) {
      await flutterTts.setLanguage("zh-CN");
      await flutterTts.setSpeechRate(0.5); // Slower rate for better comprehension
      final usesText = data.usesZh != null && data.usesZh!.isNotEmpty ? data.usesZh! : data.uses;
      final sideEffectsText = data.sideEffectsZh != null && data.sideEffectsZh!.isNotEmpty ? data.sideEffectsZh! : data.sideEffects;
      final text = "${data.nameZh}。用途：$usesText。副作用：$sideEffectsText";
      await flutterTts.speak(text);
    } else {
      await flutterTts.setLanguage("en-US");
      await flutterTts.setSpeechRate(0.5); // Slower rate for better comprehension
      final text = "Uses: ${data.uses}. Side Effects: ${data.sideEffects}";
      await flutterTts.speak(text);
    }
  }

  // Old MedicationData class removed - now using repository

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppTranslations.medicationDetails(widget.appLanguage)),
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final data = _medicationData;
    if (data == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(AppTranslations.medicationDetails(widget.appLanguage)),
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
        body: Center(
          child: Text(
            widget.appLanguage ? '药物信息不可用' : 'Medication information not available',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.medicationDetails(widget.appLanguage)),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          // Language toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'EN',
                  style: TextStyle(
                    color: !_isChinese ? Colors.blue : Colors.grey,
                    fontWeight: !_isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                Switch(
                  value: _isChinese,
                  onChanged: (value) async {
                    // Stop TTS if playing
                    if (_isPlaying) {
                      await flutterTts.stop();
                    }
                    setState(() {
                      _isChinese = value;
                      _isPlaying = false;
                    });
                  },
                ),
                Text(
                  '中文',
                  style: TextStyle(
                    color: _isChinese ? Colors.blue : Colors.grey,
                    fontWeight: _isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Medication name header
            Container(
              padding: const EdgeInsets.all(24.0),
              child: Row(
                children: [
                  // Sound button
                  IconButton(
                    onPressed: _speakMedicationName,
                    icon: const Icon(
                      Icons.volume_up,
                      size: 50,
                      color: Colors.blue,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 24),
                  // Medication name
                  Expanded(
                    child: Text(
                      widget.medicationName,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).brightness == Brightness.dark 
                            ? Colors.white 
                            : Colors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            // Uses + Side Effects content
            Expanded(
              child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                child: SizedBox(
                  width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Translated Name section with play button (only shown in Chinese)
                        if (_isChinese) ...[
                          // Play/Pause button
                          IconButton(
                            onPressed: _togglePlayPause,
                            icon: Icon(
                              _isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                              size: 28,
                              color: Colors.blue,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            data.nameZh,
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontSize: 18,
                              color: Theme.of(context).brightness == Brightness.dark 
                                  ? Colors.white 
                                  : Colors.black,
                            ),
                          ),
                          const SizedBox(height: 32),
                        ],
                        
                        // Uses section
                        Text(
                          AppTranslations.uses(_isChinese),
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isChinese && data.usesZh != null && data.usesZh!.isNotEmpty
                              ? data.usesZh!
                              : data.uses,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 18,
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),

                        const SizedBox(height: 32),

                        // Side Effects section (combined into Overview)
                        Text(
                          AppTranslations.sideEffects(_isChinese),
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _isChinese && data.sideEffectsZh != null && data.sideEffectsZh!.isNotEmpty
                              ? data.sideEffectsZh!
                              : data.sideEffects,
                          textAlign: TextAlign.left,
                          style: TextStyle(
                            fontSize: 18,
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  final Function(bool)? onThemeChanged;
  final bool appLanguage;
  final Function(bool)? onLanguageChanged;
  
  const SettingsPage({
    super.key, 
    this.onThemeChanged,
    this.appLanguage = false,
    this.onLanguageChanged,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String _selectedLanguage = 'Chinese';
  final ThemeStorage _themeStorage = ThemeStorage();
  final LanguageStorage _languageStorage = LanguageStorage();
  bool _isDarkMode = true;
  bool _isAppChinese = false;

  @override
  void initState() {
    super.initState();
    _isAppChinese = widget.appLanguage; // Initialize from widget parameter
    _loadTheme();
    _loadLanguage(); // Load from storage to ensure consistency
  }
  
  Future<void> _loadLanguage() async {
    final isChinese = await _languageStorage.loadAppLanguage();
    setState(() {
      _isAppChinese = isChinese;
    });
  }

  Future<void> _loadTheme() async {
    final isDarkMode = await _themeStorage.loadDarkMode();
    setState(() {
      _isDarkMode = isDarkMode;
    });
  }

  @override
  void didUpdateWidget(SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update state when appLanguage prop changes
    if (oldWidget.appLanguage != widget.appLanguage) {
      setState(() {
        _isAppChinese = widget.appLanguage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.settings(_isAppChinese)),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Language Selection section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppTranslations.language(_isAppChinese),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  Switch(
                    value: _isAppChinese,
                    onChanged: (value) async {
                      setState(() {
                        _isAppChinese = value;
                      });
                      await _languageStorage.saveAppLanguage(value);
                      if (widget.onLanguageChanged != null) {
                        widget.onLanguageChanged!(value);
                      }
                    },
                    activeThumbColor: Colors.blue,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _isAppChinese ? '中文 (Chinese)' : 'English',
                style: TextStyle(
                  fontSize: 14,
                  color: textColor.withOpacity(0.7),
                ),
              ),
              const SizedBox(height: 16),
              RadioListTile<String>(
                title: Text(
                  'Chinese',
                  style: TextStyle(color: textColor),
                ),
                value: 'Chinese',
                groupValue: _selectedLanguage,
                onChanged: (value) {
                  setState(() {
                    _selectedLanguage = value!;
                  });
                },
                activeColor: Colors.blue,
              ),
              
              const SizedBox(height: 40),
              
              // Dark/Light Mode toggle section
              Text(
                AppTranslations.translate('Theme', '主题', _isAppChinese),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppTranslations.darkMode(_isAppChinese),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 16,
                    ),
                  ),
                  Switch(
                    value: _isDarkMode,
                    onChanged: (value) async {
                      setState(() {
                        _isDarkMode = value;
                      });
                      await _themeStorage.saveDarkMode(value);
                      if (widget.onThemeChanged != null) {
                        widget.onThemeChanged!(value);
                      }
                    },
                    activeThumbColor: Colors.blue,
                  ),
                ],
              ),
              
              const SizedBox(height: 40),
              
              // About section
              Text(
                AppTranslations.about(_isAppChinese),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppTranslations.purpose(_isAppChinese),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    AppTranslations.toHelpPeople(_isAppChinese),
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    AppTranslations.createdBy(_isAppChinese),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ria Zhang',
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor.withOpacity(0.7),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _isAppChinese ? '医疗免责声明' : 'Medical Disclaimer',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isAppChinese
                        ? '此应用程序不能替代医疗建议。请务必咨询医生或药剂师。'
                        : 'This app does not replace medical advice. Always consult a doctor or pharmacist.',
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Symptom detail page
class SymptomDetailPage extends StatefulWidget {
  final String symptomName;
  final String symptomNameZh;
  final List<String> treatments;
  final List<String>? treatmentsZh;
  final List<String> seeDoctorWhen;
  final List<String> seeDoctorWhenZh;
  final bool appLanguage;
  
  const SymptomDetailPage({
    super.key,
    required this.symptomName,
    required this.symptomNameZh,
    required this.treatments,
    this.treatmentsZh,
    required this.seeDoctorWhen,
    required this.seeDoctorWhenZh,
    this.appLanguage = false,
  });

  @override
  State<SymptomDetailPage> createState() => _SymptomDetailPageState();
}

class _SymptomDetailPageState extends State<SymptomDetailPage> {
  bool _isDropdownExpanded = false;
  bool _isTcmChinese = false; // Toggle for Chinese TCM treatments

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.appLanguage ? widget.symptomNameZh : widget.symptomName),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          // Chinese TCM toggle (only show if not in Complete Chinese Mode)
          if (!widget.appLanguage && widget.treatmentsZh != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'EN',
                    style: TextStyle(
                      color: !_isTcmChinese ? Colors.blue : Colors.grey,
                      fontWeight: !_isTcmChinese ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                  ),
                  Switch(
                    value: _isTcmChinese,
                    onChanged: (value) {
                      setState(() {
                        _isTcmChinese = value;
                      });
                    },
                  ),
                  Text(
                    '中文',
                    style: TextStyle(
                      color: _isTcmChinese ? Colors.blue : Colors.grey,
                      fontWeight: _isTcmChinese ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
              // Symptom name
              Text(
                widget.appLanguage ? widget.symptomNameZh : widget.symptomName,
                                  style: TextStyle(
                  fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).brightness == Brightness.dark 
                                        ? Colors.white 
                                        : Colors.black,
                                  ),
                                ),
              const SizedBox(height: 32),
              
              // TCM Treatments section
              Text(
                widget.appLanguage ? '中医治疗方案' : 'TCM Treatments',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white 
                      : Colors.black,
                ),
              ),
              const SizedBox(height: 16),
              
              // Treatments list
              ...((widget.appLanguage || _isTcmChinese) && widget.treatmentsZh != null 
                  ? widget.treatmentsZh! 
                  : widget.treatments).map((treatment) => Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16.0),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).brightness == Brightness.dark 
                                        ? const Color(0xFF1E1E1E) 
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.withOpacity(0.3),
                                    ),
                                  ),
                  child: Text(
                    treatment,
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).brightness == Brightness.dark 
                          ? Colors.white 
                          : Colors.black,
                    ),
                  ),
                ),
              )),
              
              const SizedBox(height: 32),
              
              // Important disclaimer with dropdown
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16.0),
                                          decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.orange.withOpacity(0.2)
                      : Colors.orange.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.orange.withOpacity(0.5),
                    width: 2,
                  ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.orange,
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            (widget.appLanguage || _isTcmChinese)
                                ? '重要提示：如果症状加重或持续不退，请及时就医。这些建议仅适用于轻微症状。'
                                : 'Important: If symptoms worsen or persist, please consult a doctor. These suggestions are for mild symptoms only.',
                                                style: TextStyle(
                                                  fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context).brightness == Brightness.dark 
                                  ? Colors.orange[200]
                                  : Colors.orange[900],
                            ),
                                                ),
                                              ),
                                            ],
                                          ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () {
                        setState(() {
                          _isDropdownExpanded = !_isDropdownExpanded;
                        });
                      },
                      child: Row(
                        children: [
                          Text(
                            (widget.appLanguage || _isTcmChinese) ? '何时就医' : 'When to see a doctor',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).brightness == Brightness.dark 
                                  ? Colors.orange[200]
                                  : Colors.orange[900],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            _isDropdownExpanded ? Icons.expand_less : Icons.expand_more,
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.orange[200]
                                : Colors.orange[900],
                            size: 20,
                              ),
                            ],
                          ),
                        ),
                    if (_isDropdownExpanded) ...[
                      const SizedBox(height: 12),
                      ...((widget.appLanguage || _isTcmChinese) ? widget.seeDoctorWhenZh : widget.seeDoctorWhen).map((item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8.0, left: 36.0),
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                            Text(
                              '• ',
                                  style: TextStyle(
                                fontSize: 14,
                                    color: Theme.of(context).brightness == Brightness.dark 
                                    ? Colors.orange[200]
                                    : Colors.orange[900],
                                ),
                              ),
                              Expanded(
                              child: Text(
                                item,
                                style: TextStyle(
                                  fontSize: 14,
                                    color: Theme.of(context).brightness == Brightness.dark 
                                      ? Colors.orange[200]
                                      : Colors.orange[900],
                                ),
                              ),
                            ),
                          ],
                        ),
                      )),
                    ],
                  ],
                ),
              ),
                            ],
                          ),
                        ),
      ),
    );
  }
}

// Symptoms page - new default TCM page
class TCMSymptomsPage extends StatefulWidget {
  final bool appLanguage;
  
  const TCMSymptomsPage({super.key, this.appLanguage = false});

  @override
  State<TCMSymptomsPage> createState() => _TCMSymptomsPageState();
}

class _TCMSymptomsPageState extends State<TCMSymptomsPage> {
  // Common symptoms with their Chinese names and TCM treatments
  final List<Map<String, dynamic>> _symptoms = [
    {
      'name': 'Cough',
      'nameZh': '咳嗽',
      'treatments': [
        'Honey and warm water: Mix 1-2 teaspoons of honey in warm water. Honey has natural soothing properties that can help reduce throat irritation.',
        'Ginger tea: Slice fresh ginger and steep in hot water for 10 minutes. Ginger has anti-inflammatory properties that can help ease cough.',
        'Peppermint tea: Drink warm peppermint tea to help soothe the throat and reduce coughing.',
        'Steam inhalation: Inhale steam from hot water (be careful not to burn yourself) to help moisten the airways.',
      ],
      'treatmentsZh': [
        '蜂蜜温水：在温水中混合1-2茶匙蜂蜜。蜂蜜具有天然舒缓特性，有助于减少喉咙刺激。',
        '姜茶：将新鲜生姜切片，在热水中浸泡10分钟。生姜具有抗炎特性，有助于缓解咳嗽。',
        '薄荷茶：饮用温热的薄荷茶有助于舒缓喉咙并减少咳嗽。',
        '蒸汽吸入：从热水中吸入蒸汽（小心不要烫伤自己）有助于湿润气道。',
      ],
      'seeDoctorWhen': [
        'Symptoms persist for 2-3 weeks',
        'Is accompanied by high fever',
        'Produces blood',
      ],
      'seeDoctorWhenZh': [
        '症状持续2-3周',
        '伴有高烧',
        '咳血',
      ],
    },
    {
      'name': 'Fever',
      'nameZh': '发烧',
      'treatments': [
        'Stay hydrated: Drink plenty of warm water or herbal teas to help regulate body temperature.',
        'Cool compress: Apply a cool, damp cloth to the forehead to help reduce fever.',
        'Rest: Get plenty of rest to allow your body to recover.',
        'Chrysanthemum tea: Drink chrysanthemum tea which is traditionally used to help reduce fever.',
      ],
      'treatmentsZh': [
        '保持水分：多喝温水或草药茶，有助于调节体温。',
        '冷敷：在前额敷上凉爽湿润的布，有助于退烧。',
        '休息：充分休息，让身体恢复。',
        '菊花茶：饮用菊花茶，传统上用于帮助退烧。',
      ],
      'seeDoctorWhen': [
        'Temperature exceeds 103°F (39.4°C)',
        'Fever lasts more than 3 days',
        'Accompanied by severe headache or stiff neck',
      ],
      'seeDoctorWhenZh': [
        '体温超过39.4°C',
        '发烧持续超过3天',
        '伴有严重头痛或颈部僵硬',
      ],
    },
    {
      'name': 'Clogged Nose',
      'nameZh': '鼻塞',
      'treatments': [
        'Steam inhalation: Inhale steam from hot water or a hot shower to help clear nasal passages.',
        'Saline nasal rinse: Use a saline solution to rinse nasal passages and reduce congestion.',
        'Ginger tea: Drink warm ginger tea to help reduce nasal inflammation.',
        'Eucalyptus oil: Add a few drops of eucalyptus oil to hot water and inhale the steam (avoid direct contact with skin).',
      ],
      'treatmentsZh': [
        '蒸汽吸入：从热水或热水淋浴中吸入蒸汽，有助于清理鼻腔。',
        '盐水鼻腔冲洗：使用盐水溶液冲洗鼻腔，减少充血。',
        '姜茶：饮用温热的姜茶，有助于减少鼻腔炎症。',
        '桉树油：在热水中加入几滴桉树油，吸入蒸汽（避免直接接触皮肤）。',
      ],
      'seeDoctorWhen': [
        'Lasts more than 10 days',
        'Accompanied by severe facial pain',
        'Green or yellow nasal discharge with fever',
      ],
      'seeDoctorWhenZh': [
        '持续超过10天',
        '伴有严重面部疼痛',
        '出现绿色或黄色鼻涕并伴有发烧',
      ],
    },
    {
      'name': 'Sore Throat',
      'nameZh': '喉咙痛',
      'treatments': [
        'Honey and lemon: Mix honey and fresh lemon juice in warm water. Both have soothing properties.',
        'Salt water gargle: Gargle with warm salt water (1/2 teaspoon salt in a glass of warm water) several times a day.',
        'Licorice root tea: Drink licorice root tea, which is traditionally used to soothe throat irritation.',
        'Stay hydrated: Drink plenty of warm fluids to keep the throat moist.',
      ],
      'treatmentsZh': [
        '蜂蜜柠檬：在温水中混合蜂蜜和新鲜柠檬汁。两者都具有舒缓特性。',
        '盐水漱口：每天几次用温盐水漱口（一杯温水中加1/2茶匙盐）。',
        '甘草根茶：饮用甘草根茶，传统上用于舒缓喉咙刺激。',
        '保持水分：多喝温热的液体，保持喉咙湿润。',
      ],
      'seeDoctorWhen': [
        'Lasts more than a week',
        'Severe difficulty swallowing',
        'Accompanied by high fever or rash',
      ],
      'seeDoctorWhenZh': [
        '持续超过一周',
        '严重吞咽困难',
        '伴有高烧或皮疹',
      ],
    },
    {
      'name': 'Headache',
      'nameZh': '头痛',
      'treatments': [
        'Rest in a dark, quiet room: Reduce stimulation to help alleviate headache.',
        'Gentle massage: Massage the temples and neck gently to help relieve tension.',
        'Peppermint oil: Apply a small amount of peppermint oil to temples (dilute with carrier oil if sensitive).',
        'Stay hydrated: Dehydration can cause headaches, so drink plenty of water.',
      ],
      'treatmentsZh': [
        '在黑暗安静的房间休息：减少刺激有助于缓解头痛。',
        '轻柔按摩：轻柔按摩太阳穴和颈部，有助于缓解紧张。',
        '薄荷油：在太阳穴涂抹少量薄荷油（如果敏感，用基础油稀释）。',
        '保持水分：脱水可能导致头痛，所以要多喝水。',
      ],
      'seeDoctorWhen': [
        'Sudden, severe headache',
        'Headache after head injury',
        'Accompanied by confusion, vision changes, or fever',
      ],
      'seeDoctorWhenZh': [
        '突然剧烈头痛',
        '头部受伤后头痛',
        '伴有意识模糊、视力变化或发烧',
      ],
    },
    {
      'name': 'Nausea',
      'nameZh': '恶心',
      'treatments': [
        'Ginger tea: Ginger is well-known for its anti-nausea properties. Drink ginger tea or chew on a small piece of fresh ginger.',
        'Small, frequent meals: Eat small amounts of bland food throughout the day instead of large meals.',
        'Peppermint tea: Sip on peppermint tea to help soothe the stomach.',
        'Deep breathing: Practice slow, deep breathing to help reduce nausea.',
      ],
      'treatmentsZh': [
        '姜茶：生姜以其抗恶心特性而闻名。饮用姜茶或咀嚼一小片新鲜生姜。',
        '少食多餐：全天少量进食清淡食物，而不是大餐。',
        '薄荷茶：小口饮用薄荷茶，有助于舒缓胃部。',
        '深呼吸：练习缓慢的深呼吸，有助于减少恶心。',
      ],
      'seeDoctorWhen': [
        'Persists for more than a few days',
        'Unable to keep fluids down',
        'Accompanied by severe abdominal pain',
      ],
      'seeDoctorWhenZh': [
        '持续数天',
        '无法保持液体摄入',
        '伴有严重腹痛',
      ],
    },
    {
      'name': 'Fatigue',
      'nameZh': '疲劳',
      'treatments': [
        'Adequate rest: Ensure you get 7-9 hours of quality sleep each night.',
        'Balanced diet: Eat nutritious meals with plenty of vegetables and whole grains.',
        'Gentle exercise: Light walking or stretching can help boost energy levels.',
        'Ginseng tea: Traditional Chinese medicine uses ginseng to help combat fatigue (use with caution, consult if on medications).',
      ],
      'treatmentsZh': [
        '充分休息：确保每晚获得7-9小时的高质量睡眠。',
        '均衡饮食：食用富含蔬菜和全谷物的营养餐。',
        '轻柔运动：轻度步行或拉伸有助于提高能量水平。',
        '人参茶：传统中医使用人参来帮助对抗疲劳（谨慎使用，如服用药物请咨询）。',
      ],
      'seeDoctorWhen': [
        'Persists for more than 2 weeks',
        'Severe fatigue that interferes with daily activities',
        'Accompanied by unexplained weight loss or fever',
      ],
      'seeDoctorWhenZh': [
        '持续超过2周',
        '严重疲劳影响日常活动',
        '伴有不明原因体重减轻或发烧',
      ],
    },
    {
      'name': 'Insomnia',
      'nameZh': '失眠',
      'treatments': [
        'Establish a sleep routine: Go to bed and wake up at the same time each day.',
        'Chamomile tea: Drink chamomile tea before bedtime to promote relaxation.',
        'Avoid screens before bed: Reduce exposure to blue light from devices 1 hour before sleep.',
        'Relaxation techniques: Practice meditation or gentle stretching before bed.',
      ],
      'treatmentsZh': [
        '建立睡眠规律：每天在同一时间上床睡觉和起床。',
        '洋甘菊茶：睡前饮用洋甘菊茶，促进放松。',
        '睡前避免屏幕：睡前1小时减少接触设备发出的蓝光。',
        '放松技巧：睡前练习冥想或轻柔拉伸。',
      ],
      'seeDoctorWhen': [
        'Lasts more than 3 weeks',
        'Severely impacts daily functioning',
        'Accompanied by excessive daytime sleepiness or mood changes',
      ],
      'seeDoctorWhenZh': [
        '持续超过3周',
        '严重影响日常功能',
        '伴有白天过度嗜睡或情绪变化',
      ],
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.appLanguage ? '症状' : 'Symptoms'),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(24.0),
          itemCount: _symptoms.length,
          itemBuilder: (context, index) {
            final symptom = _symptoms[index];
            return Padding(
                                padding: const EdgeInsets.only(bottom: 12.0),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SymptomDetailPage(
                          symptomName: symptom['name'] as String,
                          symptomNameZh: symptom['nameZh'] as String,
                          treatments: symptom['treatments'] as List<String>,
                          treatmentsZh: symptom['treatmentsZh'] as List<String>?,
                          seeDoctorWhen: symptom['seeDoctorWhen'] as List<String>,
                          seeDoctorWhenZh: symptom['seeDoctorWhenZh'] as List<String>,
                          appLanguage: widget.appLanguage,
                                          ),
                                        ),
                                      );
                                    },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    backgroundColor: Theme.of(context).brightness == Brightness.dark 
                                        ? const Color(0xFF1E1E1E) 
                                        : Colors.white,
                    foregroundColor: Theme.of(context).brightness == Brightness.dark 
                        ? Colors.white 
                        : Colors.black,
                    shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: Theme.of(context).brightness == Brightness.dark 
                            ? Colors.grey.withOpacity(0.3) 
                            : Colors.blue.withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      widget.appLanguage 
                          ? symptom['nameZh'] as String
                          : symptom['name'] as String,
                      style: const TextStyle(
                                                  fontSize: 16,
                      ),
                    ),
                  ),
                ),
                                        ),
                                      );
                                    },
        ),
      ),
    );
  }
}

class NotepadPage extends StatefulWidget {
  final bool appLanguage;
  
  const NotepadPage({super.key, this.appLanguage = false});

  @override
  State<NotepadPage> createState() => _NotepadPageState();
}

class _NotepadPageState extends State<NotepadPage> {
  final TextEditingController _textController = TextEditingController();
  final NoteStorage _noteStorage = NoteStorage();
  Timer? _autoSaveTimer;
  bool _isSaving = false;
  String _saveStatus = '';
  String? _activeHistoryId;
  static const String _dontShowNewDialogKey = 'dont_show_new_notepad_dialog';

  @override
  void initState() {
    super.initState();
    _loadNotes();
    _loadActiveHistoryId();
    _startAutoSave();
  }

  Future<void> _loadNotes() async {
    final savedText = await _noteStorage.loadNote();
    if (savedText != null && mounted) {
      _textController.text = savedText;
    }
  }

  Future<void> _loadActiveHistoryId() async {
    final activeId = await _noteStorage.getActiveHistoryId();
    if (mounted) {
      setState(() {
        _activeHistoryId = activeId;
      });
    }
  }

  /// Save notes silently (without UI updates) - used for auto-save on page exit
  Future<void> _saveNotesSilently() async {
    try {
      await _noteStorage.saveNote(_textController.text);
      
      // Update history if there's an active history note, otherwise create a new one
      if (_activeHistoryId != null) {
        await _noteStorage.updateHistoryNote(_activeHistoryId!, _textController.text);
      } else if (_textController.text.trim().isNotEmpty) {
        // Create a new history entry only if there's content
        final newHistoryId = await _noteStorage.createHistoryNote(_textController.text);
        if (mounted) {
          setState(() {
            _activeHistoryId = newHistoryId;
          });
        }
      }
    } catch (e) {
      // Log the error for debugging but don't show UI updates
      debugPrint('Error auto-saving note: $e');
    }
  }

  Future<void> _saveNotes() async {
    setState(() {
      _isSaving = true;
      _saveStatus = 'Saving...';
    });

    try {
      await _noteStorage.saveNote(_textController.text);
      
      // Update history if there's an active history note, otherwise create a new one
      if (_activeHistoryId != null) {
        await _noteStorage.updateHistoryNote(_activeHistoryId!, _textController.text);
      } else {
        // Create a new history entry
        final newHistoryId = await _noteStorage.createHistoryNote(_textController.text);
        if (mounted) {
          setState(() {
            _activeHistoryId = newHistoryId;
          });
        }
      }
      
      if (mounted) {
        setState(() {
          _saveStatus = 'Saved';
        });
        // Clear status message after 2 seconds
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            setState(() {
              _saveStatus = '';
            });
          }
        });
      }
    } catch (e) {
      // Log the error for debugging
      debugPrint('Error saving note: $e');
      if (mounted) {
        setState(() {
          _saveStatus = 'Error saving';
        });
        // Clear error message after 3 seconds
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _saveStatus = '';
            });
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _createNewNotepad() async {
    // Check if user has opted to not show the dialog again
    final prefs = await SharedPreferences.getInstance();
    final dontShowAgain = prefs.getBool(_dontShowNewDialogKey) ?? false;
    
    bool shouldProceed = true;
    
    // Show dialog if user hasn't dismissed it
    if (!dontShowAgain) {
      shouldProceed = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) {
          bool dontShow = false;
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('New Notepad'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Are you sure you want to make a new notepad? The previous notepad can be seen in History and cannot be edited.',
                    ),
                    const SizedBox(height: 16),
                    CheckboxListTile(
                      title: const Text('Don\'t show again'),
                      value: dontShow,
                      onChanged: (value) {
                        setDialogState(() {
                          dontShow = value ?? false;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop(false);
                    },
                    child: const Text('No'),
                  ),
                  TextButton(
                    onPressed: () async {
                      if (dontShow) {
                        await prefs.setBool(_dontShowNewDialogKey, true);
                      }
                      if (context.mounted) {
                        Navigator.of(context).pop(true);
                      }
                    },
                    child: const Text('Yes'),
                  ),
                ],
              );
            },
          );
        },
      ) ?? false;
    }
    
    if (!shouldProceed) {
      return;
    }
    
    try {
      // Save current note to history if it's not empty
      if (_textController.text.trim().isNotEmpty) {
        // If there's an active history note, update it first
        if (_activeHistoryId != null) {
          await _noteStorage.updateHistoryNote(_activeHistoryId!, _textController.text);
        } else {
          // Create a new history entry
          await _noteStorage.createHistoryNote(_textController.text);
        }
      }
      
      // Clear the notepad
      if (mounted) {
        setState(() {
          _textController.clear();
          _activeHistoryId = null;
        });
        // Clear the active history ID in storage
        await _noteStorage.setActiveHistoryId(null);
        // Clear the saved note
        await _noteStorage.saveNote('');
      }
    } catch (e) {
      debugPrint('Error creating new notepad: $e');
    }
  }

  void _startAutoSave() {
    // Auto-save every 2 minutes
    _autoSaveTimer = Timer.periodic(const Duration(minutes: 2), (timer) {
      if (_textController.text.isNotEmpty) {
        _saveNotes();
      }
    });
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    // Auto-save when leaving the page
    _saveNotesSilently();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) {
          // Auto-save when navigating away
          _saveNotesSilently();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppTranslations.notepad(widget.appLanguage)),
          backgroundColor: Theme.of(context).colorScheme.surface,
        ),
      body: SafeArea(
        child: Column(
          children: [
            // Large text box covering most of the screen
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: TextField(
                  controller: _textController,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(
                    hintText: widget.appLanguage ? '在此输入您的笔记...' : 'Type your notes here...',
                    hintStyle: TextStyle(color: Colors.grey[600]),
                    filled: true,
                    fillColor: Theme.of(context).brightness == Brightness.dark 
                        ? Colors.black 
                        : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.grey.withOpacity(0.3),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Colors.grey.withOpacity(0.3),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Colors.blue,
                        width: 2,
                      ),
                    ),
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark 
                        ? Colors.white 
                        : Colors.black,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
            
            // Save status and buttons at the bottom
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_saveStatus.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: Text(
                        _saveStatus,
                        style: TextStyle(
                          color: _saveStatus == 'Saved' 
                              ? Colors.green 
                              : Colors.red,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      // New button
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton(
                            onPressed: _isSaving ? null : _createNewNotepad,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              side: BorderSide(
                                color: Theme.of(context).brightness == Brightness.dark 
                                    ? Colors.white70 
                                    : Colors.black54,
                              ),
                            ),
                            child: Text(
                              widget.appLanguage ? '新建' : 'New',
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Save button
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 56,
                          child: ElevatedButton.icon(
                            onPressed: _isSaving ? null : _saveNotes,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                    ),
                                  )
                                : const Icon(Icons.save, size: 24),
                            label: Text(
                              _isSaving 
                                  ? (widget.appLanguage ? '保存中...' : 'Saving...')
                                  : (widget.appLanguage ? '保存' : 'Save'),
                              style: const TextStyle(fontSize: 18),
                            ),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 16,
                              ),
                              backgroundColor: Theme.of(context).brightness == Brightness.dark 
                                  ? null 
                                  : Colors.white,
                              foregroundColor: Theme.of(context).brightness == Brightness.dark 
                                  ? null 
                                  : Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class TranscriptPage extends StatefulWidget {
  final bool appLanguage;
  
  const TranscriptPage({super.key, this.appLanguage = false});

  @override
  State<TranscriptPage> createState() => _TranscriptPageState();
}

class _TranscriptPageState extends State<TranscriptPage> {
  final TranscriptStorage _transcriptStorage = TranscriptStorage();
  String _originalTranscript = ''; // Raw STT result
  String _translatedTranscriptZh = ''; // Cached Chinese translation
  bool _isLoading = true;
  bool _isChinese = false;
  bool _isTranslating = false;

  @override
  void initState() {
    super.initState();
    _loadTranscript();
  }

  Future<void> _loadTranscript() async {
    setState(() {
      _isLoading = true;
    });
    
    final transcript = await _transcriptStorage.loadTranscript();
    
    // DEBUG TO REMOVE: Transcript loaded from storage
    debugPrint('DEBUG: _loadTranscript - loaded from storage, length: ${transcript.length}');
    
    // Set _originalTranscript FIRST in setState, then trigger translation
    setState(() {
      _originalTranscript = transcript; // Single source of truth - set BEFORE translation
      _translatedTranscriptZh = ''; // Clear cached translation for new transcript
      _isLoading = false;
    });
    
    // DEBUG TO REMOVE: State updated with original transcript
    debugPrint('DEBUG: _loadTranscript - setState complete. _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
    
    // Trigger translation in background (only if transcript is not empty)
    if (_originalTranscript.trim().isNotEmpty) {
      // Test translator first to verify it works
      _testTranslator();
      _translateTranscript();
    }
  }

  final GoogleTranslator _translator = GoogleTranslator();
  
  // Test method to verify translator works
  Future<void> _testTranslator() async {
    try {
      debugPrint('DEBUG: _testTranslator - Testing with "Hello"');
      final testTranslation = await _translator.translate('Hello', from: 'en', to: 'zh');
      debugPrint('DEBUG: _testTranslator - Result: ${testTranslation.text}');
      debugPrint('DEBUG: _testTranslator - Result type: ${testTranslation.runtimeType}');
      debugPrint('DEBUG: _testTranslator - Result length: ${testTranslation.text.length}');
      if (testTranslation.text.isEmpty) {
        debugPrint('DEBUG: _testTranslator - WARNING: Translator returned empty string for test!');
      }
    } catch (e, stackTrace) {
      debugPrint('DEBUG: _testTranslator - Error: $e');
      debugPrint('DEBUG: _testTranslator - Stack trace: $stackTrace');
    }
  }
  
  Future<void> _translateTranscript() async {
    // DEBUG TO REMOVE: Translation triggered
    debugPrint('DEBUG: _translateTranscript called. _originalTranscript length: ${_originalTranscript.length}');
    
    if (_originalTranscript.trim().isEmpty) {
      debugPrint('DEBUG: _translateTranscript - skipping, _originalTranscript is empty');
      return;
    }
    
    setState(() {
      _isTranslating = true;
      // DO NOT modify _originalTranscript here - it's the source of truth
    });
    
    // DEBUG TO REMOVE: Translation state set
    debugPrint('DEBUG: _translateTranscript - setState(_isTranslating=true). _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
    
    try {
      debugPrint('DEBUG: _translateTranscript - calling _translateToChinese with _originalTranscript length: ${_originalTranscript.length}');
      final translated = await _translateToChinese(_originalTranscript);
      debugPrint('DEBUG: _translateTranscript - _translateToChinese returned. Length: ${translated.length}');
      
      if (mounted) {
        setState(() {
          _translatedTranscriptZh = translated; // ONLY update _translatedTranscriptZh, never _originalTranscript
          _isTranslating = false;
        });
        // DEBUG TO REMOVE: Translation succeeded
        debugPrint('DEBUG: _translateTranscript - setState complete (SUCCESS). _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
        if (_translatedTranscriptZh.isEmpty) {
          debugPrint('DEBUG: _translateTranscript - WARNING: _translatedTranscriptZh is empty after successful translation!');
        }
      }
    } catch (e, stackTrace) {
      debugPrint('DEBUG: _translateTranscript - translation failed: $e');
      debugPrint('DEBUG: _translateTranscript - stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          // On error, set empty string (will show fallback in UI)
          _translatedTranscriptZh = '';
          _isTranslating = false;
        });
        // DEBUG TO REMOVE: Translation failed
        debugPrint('DEBUG: _translateTranscript - setState complete (FAILED). _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
      }
    }
  }
  
  Future<String> _translateToChinese(String text) async {
    if (text.trim().isEmpty) {
      debugPrint('DEBUG: _translateToChinese - input is empty');
      return text;
    }
    
    try {
      // Remove medication markers before translation
      final medicationStartPattern = RegExp(r'<MEDICATIONS_START>.*?</MEDICATIONS_END>', dotAll: true);
      final cleanText = text.replaceAll(medicationStartPattern, '').trim();
      
      debugPrint('DEBUG: _translateToChinese - input length: ${text.length}, cleanText length: ${cleanText.length}');
      debugPrint('DEBUG: _translateToChinese - cleanText preview: "${cleanText.substring(0, cleanText.length > 100 ? 100 : cleanText.length)}"');
      
      if (cleanText.isEmpty) {
        debugPrint('DEBUG: _translateToChinese - cleanText is empty after removing medications');
        return text;
      }
      
      // Translate the entire text at once for better quality and performance
      debugPrint('DEBUG: _translateToChinese - calling translator.translate()...');
      debugPrint('DEBUG: _translateToChinese - attempting translation from "en" to "zh"');
      
      // Try different language codes if 'zh' doesn't work
      Translation translation;
      try {
        translation = await _translator.translate(cleanText, from: 'en', to: 'zh');
      } catch (e) {
        debugPrint('DEBUG: _translateToChinese - "zh" failed, trying "zh-cn": $e');
        try {
          translation = await _translator.translate(cleanText, from: 'en', to: 'zh-cn');
        } catch (e2) {
          debugPrint('DEBUG: _translateToChinese - "zh-cn" failed, trying "zh-CN": $e2');
          translation = await _translator.translate(cleanText, from: 'en', to: 'zh-CN');
        }
      }
      
      final translated = translation.text;
      
      debugPrint('DEBUG: _translateToChinese - translation object received. Type: ${translation.runtimeType}');
      debugPrint('DEBUG: _translateToChinese - translated.text length: ${translated.length}');
      debugPrint('DEBUG: _translateToChinese - translated.text preview: "${translated.length > 100 ? translated.substring(0, 100) : translated}"');
      
      if (translated.isEmpty) {
        debugPrint('DEBUG: _translateToChinese - WARNING: Translation returned empty string! Returning original text.');
        return text; // Return original if translation is empty
      }
      
      // DEBUG TO REMOVE: Translation result
      debugPrint('DEBUG: _translateToChinese - success. Input length: ${cleanText.length}, Output length: ${translated.length}');
      
      return translated;
    } catch (e, stackTrace) {
      debugPrint('DEBUG: _translateToChinese - exception: $e');
      debugPrint('DEBUG: _translateToChinese - stack trace: $stackTrace');
      // Re-throw to let caller handle it
      rethrow;
    }
  }

  List<Map<String, String>> _extractMedications(String transcript) {
    final medicationStartPattern = RegExp(r'<MEDICATIONS_START>(.*?)</MEDICATIONS_END>', dotAll: true);
    final match = medicationStartPattern.firstMatch(transcript);
    
    if (match != null) {
      try {
        final medicationsJson = match.group(1)?.trim();
        if (medicationsJson != null) {
          final List<dynamic> medications = json.decode(medicationsJson);
          return medications.map((med) => Map<String, String>.from(med)).toList();
        }
      } catch (e) {
        debugPrint('Error parsing medications: $e');
      }
    }
    
    return [];
  }

  Future<List<Widget>> _buildTranscriptContent() async {
    final List<Widget> widgets = [];
    
    // DEBUG TO REMOVE: Build content called
    debugPrint('DEBUG: _buildTranscriptContent - called. _isChinese: $_isChinese, _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
    
    // Extract medications before removing markers (always use _originalTranscript for medication extraction)
    final medications = _extractMedications(_originalTranscript);
    
    // Remove medication markers and extract clean text
    final medicationStartPattern = RegExp(r'<MEDICATIONS_START>.*?</MEDICATIONS_END>', dotAll: true);
    
    // Single source of truth: choose which transcript string to display
    String sourceTranscript;
    if (_isChinese) {
      // Use cached Chinese translation
      if (_translatedTranscriptZh.isEmpty && _isTranslating) {
        // Show "Translating..." placeholder if still translating
        widgets.add(
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    'Translating...',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark 
                          ? Colors.white 
                          : Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return widgets;
      }
      
      // Use translated transcript, fallback to original if empty
      if (_translatedTranscriptZh.isEmpty) {
        sourceTranscript = _originalTranscript;
        // DEBUG TO REMOVE: Translation unavailable, using original
        debugPrint('DEBUG: _buildTranscriptContent - Chinese mode but translation empty, using original. _originalTranscript length: ${_originalTranscript.length}');
      } else {
        sourceTranscript = _translatedTranscriptZh;
        // DEBUG TO REMOVE: Using translated transcript
        debugPrint('DEBUG: _buildTranscriptContent - using Chinese. _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
      }
    } else {
      // Use original English transcript
      sourceTranscript = _originalTranscript;
      // DEBUG TO REMOVE: Using original transcript
      debugPrint('DEBUG: _buildTranscriptContent - using English. _originalTranscript length: ${_originalTranscript.length}');
    }
    
    // Remove medication markers for display
    final cleanTranscript = sourceTranscript.replaceAll(medicationStartPattern, '').trim();
    
    // DEBUG TO REMOVE: Final display string
    debugPrint('DEBUG: _buildTranscriptContent - returning. Source: ${_isChinese ? "Chinese" : "English"}, source length: ${sourceTranscript.length}, clean length: ${cleanTranscript.length}');
    
    if (cleanTranscript.isNotEmpty) {
      widgets.add(
        SelectableText(
          cleanTranscript,
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark 
                ? Colors.white 
                : Colors.black,
            fontSize: 16,
            height: 1.5,
          ),
        ),
      );
    }
    
    // Add medication table if medications exist
    if (medications.isNotEmpty) {
      widgets.add(const SizedBox(height: 24));
      widgets.add(
        Text(
          AppTranslations.recognizedMedications(widget.appLanguage),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).brightness == Brightness.dark 
                ? Colors.white 
                : Colors.black,
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
      widgets.add(
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark 
                ? const Color(0xFF1E1E1E) 
                : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.grey.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(1),
              1: FlexColumnWidth(1),
            },
            children: [
              // Header row
              TableRow(
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.2),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                  ),
                ),
                children: [
                  TableCell(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'English',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? Colors.white 
                              : Colors.black,
                        ),
                      ),
                    ),
                  ),
                  TableCell(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        AppTranslations.chinese(widget.appLanguage),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? Colors.white 
                              : Colors.black,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // Medication rows
              ...medications.map((med) {
                return TableRow(
                  children: [
                    TableCell(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          med['english'] ?? '',
                          style: TextStyle(
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                      ),
                    ),
                    TableCell(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          med['chinese'] ?? '',
                          style: TextStyle(
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      );
    }
    
    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.recentTranscript(widget.appLanguage)),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'EN',
                  style: TextStyle(
                    color: !_isChinese ? Colors.blue : Colors.grey,
                    fontWeight: !_isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                Switch(
                  value: _isChinese,
                  onChanged: (value) {
                    // DEBUG TO REMOVE: Toggle tapped
                    debugPrint('DEBUG: Toggle tapped. New value: $value, Current _isChinese: $_isChinese');
                    setState(() {
                      _isChinese = value;
                    });
                    // DEBUG TO REMOVE: State updated
                    debugPrint('DEBUG: Toggle - setState complete. _isChinese: $_isChinese, _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
                    
                    // Trigger translation if switching to Chinese and translation not cached
                    if (value && _translatedTranscriptZh.isEmpty && !_isTranslating) {
                      _translateTranscript();
                    }
                  },
                ),
                Text(
                  '中文',
                  style: TextStyle(
                    color: _isChinese ? Colors.blue : Colors.grey,
                    fontWeight: _isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : _originalTranscript.isEmpty
                ? const Center(
                    child: Text(
                      'No transcript available yet',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 18,
                      ),
                    ),
                  )
                : FutureBuilder<List<Widget>>(
                    key: ValueKey('$_isChinese-$_translatedTranscriptZh'), // Rebuild when language or translation changes
                    future: _buildTranscriptContent(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }
                      if (snapshot.hasError) {
                        return Center(
                          child: Text(
                            'Error: ${snapshot.error}',
                            style: const TextStyle(color: Colors.red),
                          ),
                        );
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: snapshot.data ?? [],
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class HistoryPage extends StatefulWidget {
  final bool appLanguage;
  
  const HistoryPage({super.key, this.appLanguage = false});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

// Unified history item class
class _HistoryItem {
  final String id;
  String title;
  final DateTime dateRecorded;
  final String content;
  final bool isTranscript;

  _HistoryItem({
    required this.id,
    required this.title,
    required this.dateRecorded,
    required this.content,
    required this.isTranscript,
  });

  factory _HistoryItem.fromTranscript(TranscriptSession session) {
    return _HistoryItem(
      id: session.id,
      title: session.title,
      dateRecorded: session.dateRecorded,
      content: session.transcript,
      isTranscript: true,
    );
  }

  factory _HistoryItem.fromNote(NoteSession session) {
    return _HistoryItem(
      id: session.id,
      title: session.title,
      dateRecorded: session.dateRecorded,
      content: session.content,
      isTranscript: false,
    );
  }
}

class _HistoryPageState extends State<HistoryPage> {
  final TextEditingController _searchController = TextEditingController();
  final TranscriptStorage _transcriptStorage = TranscriptStorage();
  final NoteStorage _noteStorage = NoteStorage();
  List<_HistoryItem> _allItems = [];
  List<_HistoryItem> _filteredItems = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _searchController.addListener(_filterItems);
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final transcriptSessions = await _transcriptStorage.getHistory();
      final noteSessions = await _noteStorage.getHistory();
      
      // Combine and sort by date (most recent first)
      final allItems = <_HistoryItem>[
        ...transcriptSessions.map((s) => _HistoryItem.fromTranscript(s)),
        ...noteSessions.map((s) => _HistoryItem.fromNote(s)),
      ];
      
      allItems.sort((a, b) => b.dateRecorded.compareTo(a.dateRecorded));
      
      setState(() {
        _allItems = allItems;
        _filteredItems = List.from(allItems);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading history: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _filterItems() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredItems = List.from(_allItems);
      } else {
        _filteredItems = _allItems
            .where((item) =>
                item.title.toLowerCase().contains(query) ||
                item.content.toLowerCase().contains(query))
            .toList();
      }
    });
  }

  Future<void> _updateItemTitle(_HistoryItem item, String newTitle) async {
    if (newTitle.trim().isEmpty) {
      return;
    }

    try {
      if (item.isTranscript) {
        await _transcriptStorage.updateSessionTitle(item.id, newTitle.trim());
      } else {
        await _noteStorage.updateNoteTitle(item.id, newTitle.trim());
      }
      await _loadHistory();
    } catch (e) {
      debugPrint('Error updating item title: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.history(widget.appLanguage)),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Search box at the top
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: widget.appLanguage ? '搜索...' : 'Search...',
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  filled: true,
                  fillColor: Theme.of(context).brightness == Brightness.dark 
                      ? const Color(0xFF1E1E1E) 
                      : Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Colors.grey.withOpacity(0.3),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Colors.grey.withOpacity(0.3),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Colors.blue,
                      width: 2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                ),
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white 
                      : Colors.black,
                  fontSize: 18,
                ),
              ),
            ),

            // Session list
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : _filteredItems.isEmpty
                      ? Center(
                          child: Text(
                            _allItems.isEmpty
                                ? 'No history available yet'
                                : 'No items found',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 18,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 24.0),
                          itemCount: _filteredItems.length,
                          itemBuilder: (context, index) {
                            final item = _filteredItems[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: _HistoryItemWidget(
                                item: item,
                                onTitleChanged: (newTitle) {
                                  _updateItemTitle(item, newTitle);
                                },
                                onTap: () {
                                  if (item.isTranscript) {
                                    // Convert back to TranscriptSession for the page
                                    final session = TranscriptSession(
                                      id: item.id,
                                      title: item.title,
                                      dateRecorded: item.dateRecorded,
                                      transcript: item.content,
                                    );
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => HistoryTranscriptPage(
                                          session: session,
                                          onDeleted: () {
                                            _loadHistory();
                                          },
                                          onTitleChanged: (newTitle) {
                                            _loadHistory();
                                          },
                                        ),
                                      ),
                                    );
                                  } else {
                                    // Convert back to NoteSession for the page
                                    final session = NoteSession(
                                      id: item.id,
                                      title: item.title,
                                      dateRecorded: item.dateRecorded,
                                      content: item.content,
                                    );
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => HistoryNotePage(
                                          session: session,
                                          onDeleted: () {
                                            _loadHistory();
                                          },
                                          onTitleChanged: (newTitle) {
                                            _loadHistory();
                                          },
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryItemWidget extends StatefulWidget {
  final _HistoryItem item;
  final Function(String) onTitleChanged;
  final VoidCallback onTap;

  const _HistoryItemWidget({
    required this.item,
    required this.onTitleChanged,
    required this.onTap,
  });

  @override
  State<_HistoryItemWidget> createState() => _HistoryItemWidgetState();
}

class _HistoryItemWidgetState extends State<_HistoryItemWidget> {
  bool _isHovered = false;

  String _formatDate(DateTime date) {
    final month = date.month;
    final day = date.day;
    final year = date.year;
    
    // Format time in 12-hour format with AM/PM
    int hour = date.hour;
    final minute = date.minute;
    final period = hour >= 12 ? 'PM' : 'AM';
    if (hour == 0) {
      hour = 12;
    } else if (hour > 12) {
      hour = hour - 12;
    }
    final minuteStr = minute.toString().padLeft(2, '0');
    
    return '$month/$day/$year $hour:$minuteStr $period';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return MouseRegion(
            onEnter: (_) {
              setState(() {
                _isHovered = true;
              });
            },
            onExit: (_) {
              setState(() {
                _isHovered = false;
              });
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isHovered
                    ? (isDark 
                        ? Colors.blue.withOpacity(0.1)
                        : Colors.blue.withOpacity(0.1))
                    : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.grey.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatDate(widget.item.dateRecorded),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SessionItem extends StatefulWidget {
  final TranscriptSession session;
  final Function(String) onTitleChanged;
  final VoidCallback onTap;

  const _SessionItem({
    required this.session,
    required this.onTitleChanged,
    required this.onTap,
  });

  @override
  State<_SessionItem> createState() => _SessionItemState();
}

class _SessionItemState extends State<_SessionItem> {
  bool _isHovered = false;

  String _formatDate(DateTime date) {
    final month = date.month;
    final day = date.day;
    final year = date.year;
    
    // Format time in 12-hour format with AM/PM
    int hour = date.hour;
    final minute = date.minute;
    final period = hour >= 12 ? 'PM' : 'AM';
    if (hour == 0) {
      hour = 12;
    } else if (hour > 12) {
      hour = hour - 12;
    }
    final minuteStr = minute.toString().padLeft(2, '0');
    
    return '$month/$day/$year $hour:$minuteStr $period';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return MouseRegion(
            onEnter: (_) {
              setState(() {
                _isHovered = true;
              });
            },
            onExit: (_) {
              setState(() {
                _isHovered = false;
              });
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isHovered
                    ? (isDark 
                        ? Colors.blue.withOpacity(0.2)
                        : Colors.blue.withOpacity(0.1))
                    : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.grey.withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.session.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatDate(widget.session.dateRecorded),
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// Dialog widget for delete confirmation with "Do Not Show Again" option
class _DeleteConfirmationDialog extends StatefulWidget {
  final String title;
  final String message;
  final bool appLanguage;

  const _DeleteConfirmationDialog({
    required this.title,
    required this.message,
    this.appLanguage = false,
  });

  @override
  State<_DeleteConfirmationDialog> createState() => _DeleteConfirmationDialogState();
}

class _DeleteConfirmationDialogState extends State<_DeleteConfirmationDialog> {
  bool _doNotShowAgain = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          Row(
            children: [
              Checkbox(
                value: _doNotShowAgain,
                onChanged: (value) {
                  setState(() {
                    _doNotShowAgain = value ?? false;
                  });
                },
              ),
              const Expanded(
                child: Text('Do Not Show Again'),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, {'confirmed': false, 'doNotShowAgain': false}),
          child: Text(AppTranslations.no(widget.appLanguage)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, {'confirmed': true, 'doNotShowAgain': _doNotShowAgain}),
          child: Text(AppTranslations.yes(widget.appLanguage)),
        ),
      ],
    );
  }
}

class HistoryTranscriptPage extends StatefulWidget {
  final TranscriptSession session;
  final VoidCallback? onDeleted;
  final Function(String)? onTitleChanged;
  final bool appLanguage;

  const HistoryTranscriptPage({
    super.key,
    required this.session,
    this.onDeleted,
    this.onTitleChanged,
    this.appLanguage = false,
  });

  @override
  State<HistoryTranscriptPage> createState() => _HistoryTranscriptPageState();
}

class _HistoryTranscriptPageState extends State<HistoryTranscriptPage> {
  late TextEditingController _titleController;
  bool _isEditing = false;
  bool _isChinese = false;
  final TranscriptStorage _transcriptStorage = TranscriptStorage();
  final GoogleTranslator _translator = GoogleTranslator();
  String _originalTranscript = ''; // Raw transcript from session - single source of truth
  String _translatedTranscriptZh = ''; // Cached Chinese translation
  bool _isTranslating = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.session.title);
    
    // DEBUG TO REMOVE: Initializing with session transcript
    debugPrint('DEBUG [History]: initState - widget.session.transcript length: ${widget.session.transcript.length}');
    
    // Set _originalTranscript FIRST in setState, then trigger translation
    setState(() {
      _originalTranscript = widget.session.transcript; // Single source of truth - set BEFORE translation
    });
    
    // DEBUG TO REMOVE: State set with original transcript
    debugPrint('DEBUG [History]: initState - setState complete. _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
    
    // Trigger translation in background (only if transcript is not empty)
    if (_originalTranscript.trim().isNotEmpty) {
      _translateTranscript();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _translateTranscript() async {
    // DEBUG TO REMOVE: Translation triggered
    debugPrint('DEBUG [History]: _translateTranscript called. _originalTranscript length: ${_originalTranscript.length}');
    
    if (_originalTranscript.trim().isEmpty) {
      debugPrint('DEBUG [History]: _translateTranscript - skipping, _originalTranscript is empty');
      return;
    }
    
    setState(() {
      _isTranslating = true;
      // DO NOT modify _originalTranscript here - it's the source of truth
    });
    
    // DEBUG TO REMOVE: Translation state set
    debugPrint('DEBUG [History]: _translateTranscript - setState(_isTranslating=true). _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
    
    try {
      debugPrint('DEBUG [History]: _translateTranscript - calling _translateToChinese with _originalTranscript length: ${_originalTranscript.length}');
      final translated = await _translateToChinese(_originalTranscript);
      debugPrint('DEBUG [History]: _translateTranscript - _translateToChinese returned. Length: ${translated.length}');
      
      if (mounted) {
        setState(() {
          _translatedTranscriptZh = translated; // ONLY update _translatedTranscriptZh, never _originalTranscript
          _isTranslating = false;
        });
        // DEBUG TO REMOVE: Translation succeeded
        debugPrint('DEBUG [History]: _translateTranscript - setState complete (SUCCESS). _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
        if (_translatedTranscriptZh.isEmpty) {
          debugPrint('DEBUG [History]: _translateTranscript - WARNING: _translatedTranscriptZh is empty after successful translation!');
        }
      }
    } catch (e, stackTrace) {
      debugPrint('DEBUG [History]: _translateTranscript - translation failed: $e');
      debugPrint('DEBUG [History]: _translateTranscript - stack trace: $stackTrace');
      if (mounted) {
        setState(() {
          // On error, set empty string (will show fallback in UI)
          _translatedTranscriptZh = '';
          _isTranslating = false;
        });
        // DEBUG TO REMOVE: Translation failed
        debugPrint('DEBUG [History]: _translateTranscript - setState complete (FAILED). _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
      }
    }
  }

  Future<String> _translateToChinese(String text) async {
    if (text.trim().isEmpty) {
      debugPrint('DEBUG [History]: _translateToChinese - input is empty');
      return text;
    }
    
    try {
      // Remove medication markers before translation
      final medicationStartPattern = RegExp(r'<MEDICATIONS_START>.*?</MEDICATIONS_END>', dotAll: true);
      final cleanText = text.replaceAll(medicationStartPattern, '').trim();
      
      debugPrint('DEBUG [History]: _translateToChinese - input length: ${text.length}, cleanText length: ${cleanText.length}');
      debugPrint('DEBUG [History]: _translateToChinese - cleanText preview: "${cleanText.substring(0, cleanText.length > 100 ? 100 : cleanText.length)}"');
      
      if (cleanText.isEmpty) {
        debugPrint('DEBUG [History]: _translateToChinese - cleanText is empty after removing medications');
        return text;
      }
      
      // Translate the entire text at once for better quality and performance
      debugPrint('DEBUG [History]: _translateToChinese - calling translator.translate()...');
      debugPrint('DEBUG [History]: _translateToChinese - attempting translation from "en" to "zh"');
      
      // Try different language codes if 'zh' doesn't work
      Translation translation;
      try {
        translation = await _translator.translate(cleanText, from: 'en', to: 'zh');
      } catch (e) {
        debugPrint('DEBUG [History]: _translateToChinese - "zh" failed, trying "zh-cn": $e');
        try {
          translation = await _translator.translate(cleanText, from: 'en', to: 'zh-cn');
        } catch (e2) {
          debugPrint('DEBUG [History]: _translateToChinese - "zh-cn" failed, trying "zh-CN": $e2');
          translation = await _translator.translate(cleanText, from: 'en', to: 'zh-CN');
        }
      }
      
      final translated = translation.text;
      
      debugPrint('DEBUG [History]: _translateToChinese - translation object received. Type: ${translation.runtimeType}');
      debugPrint('DEBUG [History]: _translateToChinese - translated.text length: ${translated.length}');
      debugPrint('DEBUG [History]: _translateToChinese - translated.text preview: "${translated.length > 100 ? translated.substring(0, 100) : translated}"');
      
      if (translated.isEmpty) {
        debugPrint('DEBUG [History]: _translateToChinese - WARNING: Translation returned empty string! Returning original text.');
        return text; // Return original if translation is empty
      }
      
      // DEBUG TO REMOVE: Translation result
      debugPrint('DEBUG [History]: _translateToChinese - success. Input length: ${cleanText.length}, Output length: ${translated.length}');
      
      return translated;
    } catch (e, stackTrace) {
      debugPrint('DEBUG [History]: _translateToChinese - exception: $e');
      debugPrint('DEBUG [History]: _translateToChinese - stack trace: $stackTrace');
      // Re-throw to let caller handle it
      rethrow;
    }
  }

  Future<void> _deleteSession() async {
    // Check if user has selected "Do Not Show Again"
    final prefs = await SharedPreferences.getInstance();
    final skipDeleteConfirmation = prefs.getBool('skip_delete_confirmation') ?? false;
    
    bool confirmed = false;
    bool doNotShowAgain = false;
    
    if (skipDeleteConfirmation) {
      // Skip dialog if user previously selected "Do Not Show Again"
      confirmed = true;
    } else {
      // Show dialog with "Do Not Show Again" option
      final result = await showDialog<Map<String, bool>>(
        context: context,
        builder: (context) {
          return _DeleteConfirmationDialog(
            title: AppTranslations.deleteSession(widget.appLanguage),
            message: AppTranslations.areYouSureDelete(widget.appLanguage),
            appLanguage: widget.appLanguage,
          );
        },
      );
      
      if (result != null) {
        confirmed = result['confirmed'] ?? false;
        doNotShowAgain = result['doNotShowAgain'] ?? false;
        
        // Save preference if user selected "Do Not Show Again"
        if (doNotShowAgain) {
          await prefs.setBool('skip_delete_confirmation', true);
        }
      }
    }

    if (confirmed) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final historyJson = prefs.getString('transcript_history');
        
        if (historyJson != null && historyJson.isNotEmpty) {
          final List<dynamic> historyList = json.decode(historyJson);
          final history = historyList
              .map((item) => TranscriptSession.fromJson(item))
              .toList();
          
          history.removeWhere((s) => s.id == widget.session.id);
          
          final updatedHistoryJson = json.encode(
            history.map((s) => s.toJson()).toList(),
          );
          await prefs.setString('transcript_history', updatedHistoryJson);
          
          if (widget.onDeleted != null) {
            widget.onDeleted!();
          }
          
          if (mounted) {
            Navigator.pop(context);
          }
        }
      } catch (e) {
        debugPrint('Error deleting session: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppTranslations.errorDeletingSession(widget.appLanguage))),
          );
        }
      }
    }
  }

  Future<void> _updateTitle(String newTitle) async {
    if (newTitle.trim().isEmpty) {
      return;
    }

    try {
      await _transcriptStorage.updateSessionTitle(
        widget.session.id,
        newTitle.trim(),
      );
      if (widget.onTitleChanged != null) {
        widget.onTitleChanged!(newTitle.trim());
      }
    } catch (e) {
      debugPrint('Error updating session title: $e');
    }
  }

  List<Map<String, String>> _extractMedications(String transcript) {
    final medicationStartPattern = RegExp(r'<MEDICATIONS_START>(.*?)</MEDICATIONS_END>', dotAll: true);
    final match = medicationStartPattern.firstMatch(transcript);
    
    if (match != null) {
      try {
        final medicationsJson = match.group(1)?.trim();
        if (medicationsJson != null) {
          final List<dynamic> medications = json.decode(medicationsJson);
          return medications.map((med) => Map<String, String>.from(med)).toList();
        }
      } catch (e) {
        debugPrint('Error parsing medications: $e');
      }
    }
    
    return [];
  }

  Future<List<Widget>> _buildTranscriptContent() async {
    final List<Widget> widgets = [];
    
    // DEBUG TO REMOVE: Build content called
    debugPrint('DEBUG [History]: _buildTranscriptContent - called. _isChinese: $_isChinese, _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
    
    // Extract medications before removing markers (always use _originalTranscript for medication extraction)
    final medications = _extractMedications(_originalTranscript);
    
    // Remove medication markers and extract clean text
    final medicationStartPattern = RegExp(r'<MEDICATIONS_START>.*?</MEDICATIONS_END>', dotAll: true);
    
    // Single source of truth: choose which transcript string to display
    String sourceTranscript;
    if (_isChinese) {
      // Use cached Chinese translation
      if (_translatedTranscriptZh.isEmpty && _isTranslating) {
        // Show "Translating..." placeholder if still translating
        widgets.add(
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: Column(
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    'Translating...',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark 
                          ? Colors.white 
                          : Colors.black,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        return widgets;
      }
      
      // Use translated transcript, fallback to original if empty
      if (_translatedTranscriptZh.isEmpty) {
        sourceTranscript = _originalTranscript;
        // DEBUG TO REMOVE: Translation unavailable, using original
        debugPrint('DEBUG [History]: _buildTranscriptContent - Chinese mode but translation empty, using original. _originalTranscript length: ${_originalTranscript.length}');
      } else {
        sourceTranscript = _translatedTranscriptZh;
        // DEBUG TO REMOVE: Using translated transcript
        debugPrint('DEBUG [History]: _buildTranscriptContent - using Chinese. _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
      }
    } else {
      // Use original English transcript
      sourceTranscript = _originalTranscript;
      // DEBUG TO REMOVE: Using original transcript
      debugPrint('DEBUG [History]: _buildTranscriptContent - using English. _originalTranscript length: ${_originalTranscript.length}');
    }
    
    // Remove medication markers for display
    final cleanTranscript = sourceTranscript.replaceAll(medicationStartPattern, '').trim();
    
    // DEBUG TO REMOVE: Final display string
    debugPrint('DEBUG [History]: _buildTranscriptContent - returning. Source: ${_isChinese ? "Chinese" : "English"}, source length: ${sourceTranscript.length}, clean length: ${cleanTranscript.length}');
    
    if (cleanTranscript.isNotEmpty) {
      widgets.add(
        SelectableText(
          cleanTranscript,
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark 
                ? Colors.white 
                : Colors.black,
            fontSize: 16,
            height: 1.5,
          ),
        ),
      );
    }
    
    // Add medication table if medications exist
    if (medications.isNotEmpty) {
      widgets.add(const SizedBox(height: 24));
      widgets.add(
        Text(
          AppTranslations.recognizedMedications(widget.appLanguage),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).brightness == Brightness.dark 
                ? Colors.white 
                : Colors.black,
          ),
        ),
      );
      widgets.add(const SizedBox(height: 12));
      widgets.add(
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark 
                ? const Color(0xFF1E1E1E) 
                : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.grey.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(1),
              1: FlexColumnWidth(1),
            },
            children: [
              // Header row
              TableRow(
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.2),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                  ),
                ),
                children: [
                  TableCell(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'English',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? Colors.white 
                              : Colors.black,
                        ),
                      ),
                    ),
                  ),
                  TableCell(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        AppTranslations.chinese(widget.appLanguage),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).brightness == Brightness.dark 
                              ? Colors.white 
                              : Colors.black,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // Medication rows
              ...medications.map((med) {
                return TableRow(
                  children: [
                    TableCell(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          med['english'] ?? '',
                          style: TextStyle(
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                      ),
                    ),
                    TableCell(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          med['chinese'] ?? '',
                          style: TextStyle(
                            color: Theme.of(context).brightness == Brightness.dark 
                                ? Colors.white 
                                : Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      );
    }
    
    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _isEditing
            ? TextField(
                controller: _titleController,
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white 
                      : Colors.black,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                ),
                autofocus: true,
                onSubmitted: (value) {
                  setState(() {
                    _isEditing = false;
                  });
                  _updateTitle(value);
                },
                onEditingComplete: () {
                  setState(() {
                    _isEditing = false;
                  });
                  _updateTitle(_titleController.text);
                },
              )
            : GestureDetector(
                onTap: () {
                  setState(() {
                    _isEditing = true;
                  });
                },
                child: Text(widget.session.title),
              ),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'EN',
                  style: TextStyle(
                    color: !_isChinese ? Colors.blue : Colors.grey,
                    fontWeight: !_isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                Switch(
                  value: _isChinese,
                  onChanged: (value) {
                    // DEBUG TO REMOVE: Toggle tapped
                    debugPrint('DEBUG [History]: Toggle tapped. New value: $value, Current _isChinese: $_isChinese');
                    setState(() {
                      _isChinese = value;
                    });
                    // DEBUG TO REMOVE: State updated
                    debugPrint('DEBUG [History]: Toggle - setState complete. _isChinese: $_isChinese, _originalTranscript length: ${_originalTranscript.length}, _translatedTranscriptZh length: ${_translatedTranscriptZh.length}');
                    
                    // Trigger translation if switching to Chinese and translation not cached
                    if (value && _translatedTranscriptZh.isEmpty && !_isTranslating) {
                      _translateTranscript();
                    }
                  },
                ),
                Text(
                  '中文',
                  style: TextStyle(
                    color: _isChinese ? Colors.blue : Colors.grey,
                    fontWeight: _isChinese ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: _deleteSession,
            tooltip: 'Delete session',
          ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<List<Widget>>(
          key: ValueKey('$_isChinese-$_translatedTranscriptZh'), // Rebuild when language or translation changes
          future: _buildTranscriptContent(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }
            if (snapshot.hasError) {
              return Center(
                child: Text(
                  'Error: ${snapshot.error}',
                  style: const TextStyle(color: Colors.red),
                ),
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: snapshot.data ?? [],
              ),
            );
          },
        ),
      ),
    );
  }
}

class HistoryNotePage extends StatefulWidget {
  final NoteSession session;
  final VoidCallback? onDeleted;
  final Function(String)? onTitleChanged;
  final bool appLanguage;

  const HistoryNotePage({
    super.key,
    required this.session,
    this.onDeleted,
    this.onTitleChanged,
    this.appLanguage = false,
  });

  @override
  State<HistoryNotePage> createState() => _HistoryNotePageState();
}

class _HistoryNotePageState extends State<HistoryNotePage> {
  late TextEditingController _titleController;
  bool _isEditing = false;
  final NoteStorage _noteStorage = NoteStorage();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.session.title);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _deleteNote() async {
    // Check if user has selected "Do Not Show Again"
    final prefs = await SharedPreferences.getInstance();
    final skipDeleteConfirmation = prefs.getBool('skip_delete_confirmation') ?? false;
    
    bool confirmed = false;
    bool doNotShowAgain = false;
    
    if (skipDeleteConfirmation) {
      // Skip dialog if user previously selected "Do Not Show Again"
      confirmed = true;
    } else {
      // Show dialog with "Do Not Show Again" option
      final result = await showDialog<Map<String, bool>>(
        context: context,
        builder: (context) {
          return _DeleteConfirmationDialog(
            title: AppTranslations.deleteNote(widget.appLanguage),
            message: AppTranslations.areYouSureDelete(widget.appLanguage),
            appLanguage: widget.appLanguage,
          );
        },
      );
      
      if (result != null) {
        confirmed = result['confirmed'] ?? false;
        doNotShowAgain = result['doNotShowAgain'] ?? false;
        
        // Save preference if user selected "Do Not Show Again"
        if (doNotShowAgain) {
          await prefs.setBool('skip_delete_confirmation', true);
        }
      }
    }

    if (confirmed) {
      try {
        await _noteStorage.deleteNote(widget.session.id);
        
        if (widget.onDeleted != null) {
          widget.onDeleted!();
        }
        
        if (mounted) {
          Navigator.pop(context);
        }
      } catch (e) {
        debugPrint('Error deleting note: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppTranslations.errorDeletingNote(widget.appLanguage))),
          );
        }
      }
    }
  }

  Future<void> _updateTitle(String newTitle) async {
    if (newTitle.trim().isEmpty) {
      return;
    }

    try {
      await _noteStorage.updateNoteTitle(
        widget.session.id,
        newTitle.trim(),
      );
      if (widget.onTitleChanged != null) {
        widget.onTitleChanged!(newTitle.trim());
      }
    } catch (e) {
      debugPrint('Error updating note title: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _isEditing
            ? TextField(
                controller: _titleController,
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white 
                      : Colors.black,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                ),
                autofocus: true,
                onSubmitted: (value) {
                  setState(() {
                    _isEditing = false;
                  });
                  _updateTitle(value);
                },
                onEditingComplete: () {
                  setState(() {
                    _isEditing = false;
                  });
                  _updateTitle(_titleController.text);
                },
              )
            : GestureDetector(
                onTap: () {
                  setState(() {
                    _isEditing = true;
                  });
                },
                child: Text(widget.session.title),
              ),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: _deleteNote,
            tooltip: 'Delete note',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: SelectableText(
            widget.session.content,
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark 
                  ? Colors.white 
                  : Colors.black,
              fontSize: 16,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}
