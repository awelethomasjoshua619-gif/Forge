import 'package:flutter/material.dart';
import '../core/theme/forge_theme.dart';
import '../services/brotherhood_realtime_service.dart';
import '../services/haptic_service.dart';

class CreateChallengeSheet extends StatefulWidget {
  const CreateChallengeSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreateChallengeSheet(),
    );
  }

  @override
  State<CreateChallengeSheet> createState() => _CreateChallengeSheetState();
}

class _CreateChallengeSheetState extends State<CreateChallengeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _targetController = TextEditingController(text: '30');
  String _selectedTag = 'Daily';
  bool _submitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    HapticService.medium();
    setState(() => _submitting = true);

    try {
      final target = int.tryParse(_targetController.text.trim()) ?? 30;
      await BrotherhoodRealtimeService.instance.createChallenge(
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        targetCount: target,
        tag: _selectedTag,
      );
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Challenge created successfully for the brotherhood.'),
            backgroundColor: Colors.white,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create challenge: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: ForgeTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ForgeTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'LAUNCH A CHALLENGE',
                style: TextStyle(
                  color: ForgeTheme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Set a high standard and invite the brotherhood to commit.',
                style: TextStyle(color: ForgeTheme.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 16),

              // Title Field
              TextFormField(
                controller: _titleController,
                style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                decoration: const InputDecoration(
                  labelText: 'Challenge Title (e.g. 100 Pushups Daily)',
                  prefixIcon: Icon(Icons.shield_outlined, size: 20),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Title is required' : null,
              ),
              const SizedBox(height: 12),

              // Description Field
              TextFormField(
                controller: _descController,
                maxLines: 2,
                style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                decoration: const InputDecoration(
                  labelText: 'Description / Standard',
                  prefixIcon: Icon(Icons.notes_rounded, size: 20),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Description is required' : null,
              ),
              const SizedBox(height: 12),

              // Target & Tag Row
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _targetController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        labelText: 'Target (reps/days)',
                        prefixIcon: Icon(Icons.flag_outlined, size: 20),
                      ),
                      validator: (v) {
                        final parsed = int.tryParse(v ?? '');
                        if (parsed == null || parsed <= 0) return 'Invalid target';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedTag,
                      dropdownColor: ForgeTheme.surface,
                      style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        labelText: 'Frequency',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Daily', child: Text('Daily')),
                        DropdownMenuItem(value: 'Weekly', child: Text('Weekly')),
                        DropdownMenuItem(value: 'Monthly', child: Text('Monthly')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedTag = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Action button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                        )
                      : const Text(
                          'POST CHALLENGE',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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


