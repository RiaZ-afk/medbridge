import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/tcm_ai_request.dart';
import '../../state/tcm_ai_providers.dart';
import '../../data/config/api_config.dart';
import '../widgets/api_key_setup_dialog.dart';
import 'tcm_ai_results_screen.dart';

/// Input screen for TCM AI guidance
class TcmAiInputScreen extends ConsumerStatefulWidget {
  final bool appLanguage; // true = Chinese, false = English

  const TcmAiInputScreen({
    super.key,
    this.appLanguage = false,
  });

  @override
  ConsumerState<TcmAiInputScreen> createState() => _TcmAiInputScreenState();
}

class _TcmAiInputScreenState extends ConsumerState<TcmAiInputScreen> {
  final _mainConcernController = TextEditingController();
  final _constitutionController = TextEditingController();
  final _timeCourseController = TextEditingController();

  @override
  void dispose() {
    _mainConcernController.dispose();
    _constitutionController.dispose();
    _timeCourseController.dispose();
    super.dispose();
  }

  Future<void> _checkApiKeyAndSubmit() async {
    // Check if API key is set
    final hasKey = await ApiConfig.hasApiKey();
    if (!hasKey) {
      // Show API key setup dialog
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => ApiKeySetupDialog(
          appLanguage: widget.appLanguage,
        ),
      );
      
      if (result != true) {
        // User cancelled or didn't save
        return;
      }
    }

    _submit();
  }

  void _submit() {
    // Check the controller value directly (more reliable than state)
    final mainConcernText = _mainConcernController.text.trim();
    if (mainConcernText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.appLanguage
                ? '请输入主要关注的问题'
                : 'Please enter your main concern',
          ),
          duration: const Duration(seconds: 3), // Auto-dismiss after 3 seconds
        ),
      );
      return;
    }

    // Update form state with text field values
    ref.read(tcmAiFormStateProvider.notifier)
      ..updateMainConcern(mainConcernText)
      ..updateConstitutionNotes(_constitutionController.text.trim().isEmpty
          ? null
          : _constitutionController.text.trim())
      ..updateTimeCourse(_timeCourseController.text.trim().isEmpty
          ? null
          : _timeCourseController.text.trim());

    final request = ref.read(tcmAiFormStateProvider).toRequest();

    // Navigate to results screen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TcmAiResultsScreen(
          request: request,
          appLanguage: widget.appLanguage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formState = ref.watch(tcmAiFormStateProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      // No AppBar when used as a tab - it's already in the parent
      body: SafeArea(
        child: Column(
          children: [
            // Settings button row at top
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.settings),
                    onPressed: () async {
                      final result = await showDialog<bool>(
                        context: context,
                        builder: (context) => ApiKeySetupDialog(
                          appLanguage: widget.appLanguage,
                        ),
                      );
                      if (result == true && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              widget.appLanguage
                                  ? 'API密钥已更新'
                                  : 'API key updated',
                            ),
                          ),
                        );
                      }
                    },
                    tooltip: widget.appLanguage ? '设置API密钥' : 'Set API Key',
                  ),
                ],
              ),
            ),
            // Scrollable content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Disclaimer banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  border: Border.all(color: Colors.orange, width: 2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Colors.orange[700]),
                        const SizedBox(width: 8),
                        Text(
                          widget.appLanguage ? '重要声明' : 'Important Disclaimer',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange[700],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.appLanguage
                          ? '此功能仅供教育用途。不构成医疗建议、诊断或治疗。不能替代专业医疗护理。如有医疗问题，请咨询合格的医疗专业人员。'
                          : 'This feature is for educational purposes only. It does not constitute medical advice, diagnosis, or treatment. It cannot replace professional medical care. Always consult qualified healthcare professionals for medical concerns.',
                      style: TextStyle(
                        fontSize: 14,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Main concern
              Text(
                widget.appLanguage ? '主要关注问题 *' : 'Main Concern *',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _mainConcernController,
                onChanged: (value) {
                  // Update state as user types
                  ref.read(tcmAiFormStateProvider.notifier)
                      .updateMainConcern(value);
                },
                decoration: InputDecoration(
                  hintText: widget.appLanguage
                      ? '描述您的症状或关注的问题...'
                      : 'Describe your symptoms or concern...',
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                ),
                maxLines: 5,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),

              const SizedBox(height: 24),

              // Age range
              Text(
                widget.appLanguage ? '年龄范围' : 'Age Range',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<AgeRange?>(
                segments: [
                  ButtonSegment(
                    value: AgeRange.child,
                    label: Text(widget.appLanguage ? '儿童' : 'Child'),
                  ),
                  ButtonSegment(
                    value: AgeRange.teen,
                    label: Text(widget.appLanguage ? '青少年' : 'Teen'),
                  ),
                  ButtonSegment(
                    value: AgeRange.adult,
                    label: Text(widget.appLanguage ? '成人' : 'Adult'),
                  ),
                ],
                selected: {formState.ageRange},
                onSelectionChanged: (Set<AgeRange?> selected) {
                  ref.read(tcmAiFormStateProvider.notifier)
                      .updateAgeRange(selected.firstOrNull);
                },
              ),

              const SizedBox(height: 24),

              // Constitution notes
              Text(
                widget.appLanguage ? '体质备注（可选）' : 'Constitution Notes (Optional)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _constitutionController,
                onChanged: (value) {
                  // Update state as user types
                  ref.read(tcmAiFormStateProvider.notifier)
                      .updateConstitutionNotes(value.trim().isEmpty ? null : value.trim());
                },
                decoration: InputDecoration(
                  hintText: widget.appLanguage
                      ? '例如：经常手脚冰凉、口干等'
                      : 'e.g., often cold hands, dry mouth, etc.',
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                ),
                maxLines: 2,
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),

              const SizedBox(height: 24),

              // Time course
              Text(
                widget.appLanguage ? '病程（可选）' : 'Time Course (Optional)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _timeCourseController,
                onChanged: (value) {
                  // Update state as user types
                  ref.read(tcmAiFormStateProvider.notifier)
                      .updateTimeCourse(value.trim().isEmpty ? null : value.trim());
                },
                decoration: InputDecoration(
                  hintText: widget.appLanguage
                      ? '例如：2天、几周、几个月等'
                      : 'e.g., 2 days, weeks, months, etc.',
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                ),
                style: TextStyle(color: isDark ? Colors.white : Colors.black),
              ),

              const SizedBox(height: 24),

              // Content toggles
              Text(
                widget.appLanguage ? '包含内容' : 'Include Content',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: Text(widget.appLanguage ? '食物建议' : 'Food Suggestions'),
                value: formState.includeFoodSuggestions,
                onChanged: (_) {
                  ref.read(tcmAiFormStateProvider.notifier).toggleFoodSuggestions();
                },
              ),
              SwitchListTile(
                title: Text(widget.appLanguage ? '穴位按压' : 'Acupressure Points'),
                value: formState.includeAcupressure,
                onChanged: (_) {
                  ref.read(tcmAiFormStateProvider.notifier).toggleAcupressure();
                },
              ),
              SwitchListTile(
                title: Text(widget.appLanguage ? '草药信息（仅教育）' : 'Herb Info (Educational Only)'),
                value: formState.includeHerbInfo,
                onChanged: (_) {
                  ref.read(tcmAiFormStateProvider.notifier).toggleHerbInfo();
                },
              ),

              const SizedBox(height: 24),

              // Language preference
              Text(
                widget.appLanguage ? '语言偏好' : 'Language Preference',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<LanguagePreference>(
                segments: [
                  ButtonSegment(
                    value: LanguagePreference.english,
                    label: const Text('English'),
                  ),
                  ButtonSegment(
                    value: LanguagePreference.chinese,
                    label: const Text('中文'),
                  ),
                  ButtonSegment(
                    value: LanguagePreference.bilingual,
                    label: const Text('Both'),
                  ),
                ],
                selected: {formState.language},
                onSelectionChanged: (Set<LanguagePreference> selected) {
                  ref.read(tcmAiFormStateProvider.notifier)
                      .updateLanguage(selected.first);
                },
              ),

              const SizedBox(height: 32),

              // Submit button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _checkApiKeyAndSubmit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(
                    widget.appLanguage ? '生成指导' : 'Generate Guidance',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

