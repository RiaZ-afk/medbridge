import 'package:flutter/material.dart';
import '../../data/config/api_config.dart';

/// Dialog for setting up API key
class ApiKeySetupDialog extends StatefulWidget {
  final bool appLanguage;

  const ApiKeySetupDialog({
    super.key,
    this.appLanguage = false,
  });

  @override
  State<ApiKeySetupDialog> createState() => _ApiKeySetupDialogState();
}

class _ApiKeySetupDialogState extends State<ApiKeySetupDialog> {
  final _apiKeyController = TextEditingController();
  bool _isLoading = false;
  bool _obscureText = true;

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _saveApiKey() async {
    final apiKey = _apiKeyController.text.trim();
    if (apiKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.appLanguage
                ? '请输入API密钥'
                : 'Please enter an API key',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await ApiConfig.setApiKey(apiKey);
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.appLanguage
                  ? 'API密钥已保存'
                  : 'API key saved successfully',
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
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      title: Text(
        widget.appLanguage ? '设置API密钥' : 'Set Up API Key',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.appLanguage
                  ? '请输入您的OpenAI API密钥。密钥将安全存储在设备上。'
                  : 'Enter your OpenAI API key. The key will be stored securely on your device.',
              style: TextStyle(
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _apiKeyController,
              decoration: InputDecoration(
                labelText: widget.appLanguage ? 'API密钥' : 'API Key',
                hintText: 'sk-...',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureText ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscureText = !_obscureText;
                    });
                  },
                ),
              ),
              obscureText: _obscureText,
              style: TextStyle(color: isDark ? Colors.white : Colors.black),
            ),
            const SizedBox(height: 8),
            Text(
              widget.appLanguage
                  ? '提示：您可以在 https://platform.openai.com/api-keys 获取API密钥'
                  : 'Tip: Get your API key from https://platform.openai.com/api-keys',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: Text(widget.appLanguage ? '取消' : 'Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _saveApiKey,
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.appLanguage ? '保存' : 'Save'),
        ),
      ],
    );
  }
}

