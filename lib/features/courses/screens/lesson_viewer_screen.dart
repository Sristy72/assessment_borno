import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/common/widgets/sync_status_banner.dart';
import '../../../core/theme/app_colors.dart';
import '../controller/learning_controller.dart';
import '../models/lms_models.dart';

class LessonViewerScreen extends StatefulWidget {
  final CourseModel course;
  final LessonModel lesson;

  const LessonViewerScreen({
    super.key,
    required this.course,
    required this.lesson,
  });

  @override
  State<LessonViewerScreen> createState() => _LessonViewerScreenState();
}

class _LessonViewerScreenState extends State<LessonViewerScreen> {
  final _learningCtrl = Get.find<LearningController>();
  final _noteController = TextEditingController();

  late int _positionSeconds;
  late bool _isCompleted;
  bool _isPlaying = false;
  String? _playbackUrl;
  Timer? _playbackTimer;
  int _ticksSinceLastSave = 0;

  @override
  void initState() {
    super.initState();
    final saved = _learningCtrl.getLessonProgress(widget.lesson.id);
    _positionSeconds = saved?.positionSeconds ?? 0;
    _isCompleted = saved?.isCompleted ?? false;
    _loadPlaybackInfo();
  }

  Future<void> _loadPlaybackInfo() async {
    if (widget.lesson.type == 'video' || widget.lesson.type == 'audio') {
      final url = await _learningCtrl.getPlaybackUrl(widget.lesson.id);
      if (mounted && url != null) {
        setState(() => _playbackUrl = url);
      }
    }
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    _noteController.dispose();
    super.dispose();
  }

  int get _duration => widget.lesson.durationSeconds ?? 120;

  void _togglePlay() {
    if (_isPlaying) {
      _pauseAndPersist();
    } else {
      setState(() {
        // Allow replaying a lesson from the start after it has finished.
        if (_positionSeconds >= _duration) {
          _positionSeconds = 0;
        }
        _isPlaying = true;
      });
      _playbackTimer?.cancel();
      _playbackTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          if (_positionSeconds < _duration) {
            _positionSeconds++;
          } else {
            _isPlaying = false;
            _isCompleted = true;
            _playbackTimer?.cancel();
            _persistProgress(immediate: true);
          }
        });
        _ticksSinceLastSave++;
        if (_ticksSinceLastSave >= 10) {
          _ticksSinceLastSave = 0;
          _persistProgress();
        }
      });
    }
  }

  void _pauseAndPersist() {
    _playbackTimer?.cancel();
    setState(() => _isPlaying = false);
    _persistProgress(immediate: true);
  }

  Future<void> _persistProgress({bool immediate = false}) async {
    await _learningCtrl.saveProgress(
      lessonId: widget.lesson.id,
      positionSeconds: _positionSeconds,
      completed: _isCompleted,
      immediateSync: immediate,
    );
  }

  Future<void> _markCompleted() async {
    _playbackTimer?.cancel();
    setState(() {
      _isPlaying = false;
      _isCompleted = true;
      if (widget.lesson.durationSeconds != null) {
        _positionSeconds = widget.lesson.durationSeconds!;
      }
    });
    await _persistProgress(immediate: true);
    if (mounted) {
      Get.snackbar(
        'Lesson Completed',
        'Progress saved locally and queued for sync.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  Future<void> _addNote() async {
    final text = _noteController.text.trim();
    if (text.isEmpty) return;
    _noteController.clear();
    await _learningCtrl.addNote(
      lessonId: widget.lesson.id,
      body: text,
    );
  }

  Future<void> _editNoteDialog(NoteModel note) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => _EditNoteDialog(initialText: note.body),
    );
    if (updated != null && updated.isNotEmpty) {
      await _learningCtrl.editNote(note: note, body: updated);
    }
  }

  String _fmtSec(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtCreatedAt(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final day = local.day.toString().padLeft(2, '0');
    final month = months[local.month - 1];
    final year = local.year;
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$day $month $year, $hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final isMedia =
        widget.lesson.type == 'video' || widget.lesson.type == 'audio';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.lesson.title),
        actions: [
          IconButton(
            tooltip: _isCompleted ? 'Completed' : 'Mark Completed',
            onPressed: _markCompleted,
            icon: Icon(
              _isCompleted
                  ? Icons.check_circle_rounded
                  : Icons.check_circle_outline_rounded,
              color: _isCompleted ? AppColors.successGreen : null,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          const SyncStatusBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Chip(
                      label: Text(widget.lesson.type.toUpperCase()),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.course.title,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (isMedia) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              widget.lesson.type == 'video'
                                  ? Icons.ondemand_video_rounded
                                  : Icons.headphones_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.lesson.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _playbackUrl != null
                                        ? 'Stream ready • Resume saved offline'
                                        : 'Offline checkpoint player (progress auto-saves)',
                                    style: TextStyle(
                                      color: Colors.white.withValues(alpha: 0.72),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Slider(
                          value: _positionSeconds.clamp(0, _duration).toDouble(),
                          min: 0,
                          max: _duration > 0 ? _duration.toDouble() : 1,
                          onChanged: (v) {
                            setState(() => _positionSeconds = v.round());
                          },
                          onChangeEnd: (_) => _persistProgress(immediate: true),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${_fmtSec(_positionSeconds)} / ${_fmtSec(_duration)}',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            Row(
                              children: [
                                FilledButton.icon(
                                  onPressed: _togglePlay,
                                  icon: Icon(
                                    _isPlaying
                                        ? Icons.pause_rounded
                                        : (_positionSeconds >= _duration
                                            ? Icons.replay_rounded
                                            : Icons.play_arrow_rounded),
                                  ),
                                  label: Text(
                                    _isPlaying
                                        ? 'Pause'
                                        : (_positionSeconds >= _duration
                                            ? 'Replay'
                                            : 'Play'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: _markCompleted,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: const BorderSide(color: Colors.white54),
                                  ),
                                  child: const Text('Complete'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (widget.lesson.content != null &&
                    widget.lesson.content!.trim().isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.offline_pin_rounded,
                                size: 18,
                                color: AppColors.successGreen,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Available Offline',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.successGreen,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SelectableText(
                            widget.lesson.content!,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!_isCompleted)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _markCompleted,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Mark Lesson Completed'),
                      ),
                    ),
                ] else if (!isMedia) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Lesson Material',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'This lesson does not include inline text content. You can still mark it completed and take offline study notes below.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 12),
                          if (!_isCompleted)
                            FilledButton.icon(
                              onPressed: _markCompleted,
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('Mark Lesson Completed'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'Offline Study Notes',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _noteController,
                        decoration: const InputDecoration(
                          hintText: 'Write a study note...',
                        ),
                        onSubmitted: (_) => _addNote(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _addNote,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Obx(() {
                  final _ = _learningCtrl.localDataRevision.value;
                  final notes = _learningCtrl.getLessonNotes(widget.lesson.id);
                  if (notes.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'No notes yet for this lesson. Notes created offline sync automatically.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    );
                  }
                  return Column(
                    children: notes.map((note) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(note.body),
                          subtitle: Text(
                            _fmtCreatedAt(note.createdAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => _editNoteDialog(note),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: AppColors.red,
                                ),
                                onPressed: () => _learningCtrl.removeNote(note),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditNoteDialog extends StatefulWidget {
  final String initialText;
  const _EditNoteDialog({required this.initialText});

  @override
  State<_EditNoteDialog> createState() => _EditNoteDialogState();
}

class _EditNoteDialogState extends State<_EditNoteDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Note'),
      content: TextField(
        controller: _ctrl,
        maxLines: 4,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Note text'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
