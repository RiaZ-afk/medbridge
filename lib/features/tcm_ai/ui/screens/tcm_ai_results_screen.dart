import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/tcm_ai_request.dart';
import '../../domain/models/tcm_ai_response.dart';
import '../../state/tcm_ai_providers.dart';

/// Results screen for TCM AI guidance
class TcmAiResultsScreen extends ConsumerStatefulWidget {
  final TcmAiRequest request;
  final bool appLanguage;

  const TcmAiResultsScreen({
    super.key,
    required this.request,
    this.appLanguage = false,
  });

  @override
  ConsumerState<TcmAiResultsScreen> createState() => _TcmAiResultsScreenState();
}

class _TcmAiResultsScreenState extends ConsumerState<TcmAiResultsScreen> {
  @override
  void initState() {
    super.initState();
    // Generate guidance when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(tcmAiGenerationProvider.notifier).generateGuidance(widget.request);
    });
  }

  Future<void> _saveToJournal() async {
    final generationState = ref.read(tcmAiGenerationProvider);
    if (generationState.response == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.appLanguage
                ? '没有可保存的结果'
                : 'No results to save',
          ),
        ),
      );
      return;
    }

    try {
      final repository = ref.read(tcmAiJournalRepositoryProvider);
      await repository.saveEntry(
        request: widget.request,
        response: generationState.response!,
        timestamp: generationState.timestamp,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.appLanguage
                  ? '已保存到日记'
                  : 'Saved to journal',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.appLanguage
                  ? '保存失败: $e'
                  : 'Failed to save: $e',
            ),
          ),
        );
      }
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.appLanguage ? '已复制到剪贴板' : 'Copied to clipboard',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final generationState = ref.watch(tcmAiGenerationProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.appLanguage ? 'TCM AI 指导结果' : 'TCM AI Guidance Results'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        actions: [
          if (generationState.response != null)
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: _saveToJournal,
              tooltip: widget.appLanguage ? '保存到日记' : 'Save to Journal',
            ),
        ],
      ),
      body: SafeArea(
        child: generationState.isLoading
            ? const Center(child: CircularProgressIndicator())
            : generationState.error != null
                ? _buildErrorView(generationState.error!, isDark)
                : generationState.response != null
                    ? _buildResultsView(generationState.response!, isDark)
                    : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildErrorView(String error, bool isDark) {
    final isRateLimit = error.toLowerCase().contains('rate limit');
    final isAuthError = error.toLowerCase().contains('authentication') || 
                       error.toLowerCase().contains('api key');
    
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isRateLimit ? Icons.schedule : Icons.error_outline,
              size: 64,
              color: isRateLimit ? Colors.orange : Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              widget.appLanguage ? '生成失败' : 'Generation Failed',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[800] : Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.grey[300] : Colors.grey[800],
                ),
              ),
            ),
            if (isRateLimit) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange[700], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.appLanguage
                            ? '提示：请等待几分钟后再试，或考虑升级您的OpenAI计划。'
                            : 'Tip: Wait a few minutes before retrying, or consider upgrading your OpenAI plan.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isAuthError) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.settings, color: Colors.red[700], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.appLanguage
                            ? '请检查设置中的API密钥是否正确。'
                            : 'Please check your API key in settings.',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    ref.read(tcmAiGenerationProvider.notifier).generateGuidance(widget.request);
                  },
                  icon: const Icon(Icons.refresh),
                  label: Text(widget.appLanguage ? '重试' : 'Retry'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                ),
                if (isAuthError) ...[
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.settings),
                    label: Text(widget.appLanguage ? '设置' : 'Settings'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsView(TcmAiResponse response, bool isDark) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // TCM Lens Summary
          _buildSection(
            title: widget.appLanguage ? 'TCM 视角总结' : 'TCM Lens Summary',
            content: response.tcmLensSummary,
            isDark: isDark,
            onCopy: () => _copyToClipboard(response.tcmLensSummary),
          ),

          const SizedBox(height: 24),

          // Possible Patterns
          if (response.possiblePatterns.isNotEmpty)
            _buildListSection(
              title: widget.appLanguage ? '可能的模式（非诊断）' : 'Possible Patterns (Not Diagnoses)',
              items: response.possiblePatterns,
              isDark: isDark,
              onCopy: () => _copyToClipboard(response.possiblePatterns.join('\n')),
            ),

          const SizedBox(height: 24),

          // Questions to Consider
          if (response.questionsToConsider.isNotEmpty)
            _buildListSection(
              title: widget.appLanguage ? '需要考虑的问题' : 'Questions to Consider',
              items: response.questionsToConsider,
              isDark: isDark,
              onCopy: () => _copyToClipboard(response.questionsToConsider.join('\n')),
            ),

          const SizedBox(height: 24),

          // Lifestyle and Food
          if (response.lifestyleAndFood.isNotEmpty)
            _buildLifestyleSection(
              title: widget.appLanguage ? '生活方式和饮食建议' : 'Lifestyle and Food Suggestions',
              items: response.lifestyleAndFood,
              isDark: isDark,
              onCopy: () {
                final text = response.lifestyleAndFood
                    .map((e) => '${e.title}\n${e.details}')
                    .join('\n\n');
                _copyToClipboard(text);
              },
            ),

          const SizedBox(height: 24),

          // Acupressure
          if (response.acupressure.isNotEmpty)
            _buildAcupressureSection(
              title: widget.appLanguage ? '穴位按压' : 'Acupressure Points',
              points: response.acupressure,
              isDark: isDark,
              onCopy: () {
                final text = response.acupressure
                    .map((e) => '${e.point}\n位置: ${e.where}\n方法: ${e.how}\n注意: ${e.caution}')
                    .join('\n\n');
                _copyToClipboard(text);
              },
            ),

          const SizedBox(height: 24),

          // Herb Info
          if (response.herbInfo.isNotEmpty)
            _buildHerbSection(
              title: widget.appLanguage ? '草药信息（仅教育）' : 'Herb Information (Educational Only)',
              herbs: response.herbInfo,
              isDark: isDark,
              onCopy: () {
                final text = response.herbInfo
                    .map((e) => '${e.category}\n${e.notes}\n安全提示: ${e.safety}')
                    .join('\n\n');
                _copyToClipboard(text);
              },
            ),

          const SizedBox(height: 24),

          // Red Flags - Always show prominently
          _buildRedFlagsSection(
            title: widget.appLanguage ? '何时寻求医疗护理' : 'When to Seek Medical Care',
            flags: response.redFlags,
            isDark: isDark,
            onCopy: () => _copyToClipboard(response.redFlags.join('\n')),
          ),

          const SizedBox(height: 24),

          // Disclaimer
          _buildSection(
            title: widget.appLanguage ? '免责声明' : 'Disclaimer',
            content: response.disclaimer,
            isDark: isDark,
            onCopy: () => _copyToClipboard(response.disclaimer),
            isImportant: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required String content,
    required bool isDark,
    required VoidCallback onCopy,
    bool isImportant = false,
  }) {
    return Card(
      color: isImportant
          ? Colors.orange.withOpacity(0.1)
          : (isDark ? const Color(0xFF1E1E1E) : Colors.white),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: onCopy,
                  tooltip: widget.appLanguage ? '复制' : 'Copy',
                ),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(
              content,
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.grey[300] : Colors.grey[800],
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListSection({
    required String title,
    required List<String> items,
    required bool isDark,
    required VoidCallback onCopy,
  }) {
    return Card(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: onCopy,
                  tooltip: widget.appLanguage ? '复制' : 'Copy',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '• ',
                        style: TextStyle(
                          fontSize: 16,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                      Expanded(
                        child: SelectableText(
                          item,
                          style: TextStyle(
                            fontSize: 14,
                            color: isDark ? Colors.grey[300] : Colors.grey[800],
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildLifestyleSection({
    required String title,
    required List<LifestyleFoodItem> items,
    required bool isDark,
    required VoidCallback onCopy,
  }) {
    return Card(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: onCopy,
                  tooltip: widget.appLanguage ? '复制' : 'Copy',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...items.map((item) => Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        item.details,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildAcupressureSection({
    required String title,
    required List<AcupressurePoint> points,
    required bool isDark,
    required VoidCallback onCopy,
  }) {
    return Card(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: onCopy,
                  tooltip: widget.appLanguage ? '复制' : 'Copy',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...points.map((point) => Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        point.point,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.appLanguage ? '位置: ' : 'Location: ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                      SelectableText(
                        point.where,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.appLanguage ? '方法: ' : 'Method: ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                      SelectableText(
                        point.how,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.appLanguage ? '注意: ' : 'Caution: ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange,
                        ),
                      ),
                      SelectableText(
                        point.caution,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.orange,
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildHerbSection({
    required String title,
    required List<HerbInfo> herbs,
    required bool isDark,
    required VoidCallback onCopy,
  }) {
    return Card(
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: onCopy,
                  tooltip: widget.appLanguage ? '复制' : 'Copy',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...herbs.map((herb) => Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        herb.category,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        herb.notes,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          widget.appLanguage ? '安全提示: ' : 'Safety: ',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        herb.safety,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.orange,
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildRedFlagsSection({
    required String title,
    required List<String> flags,
    required bool isDark,
    required VoidCallback onCopy,
  }) {
    return Card(
      color: Colors.red.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.warning, color: Colors.red[700]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.red[700],
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: onCopy,
                  tooltip: widget.appLanguage ? '复制' : 'Copy',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...flags.map((flag) => Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Colors.red[700],
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SelectableText(
                          flag,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.red[700],
                            fontWeight: FontWeight.w500,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

