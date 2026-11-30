import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/tiktok_live_controller.dart';
import '../controllers/live_controller.dart';
import '../controllers/session_controller.dart';
import '../models/live_session.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../utils/time_format.dart';
import '../widgets/common.dart';

/// Form tambah / edit sesi live, dengan validasi.
///
/// - [session] null  → tambah baru (CREATE)
/// - [session] berisi → edit (UPDATE)
/// - [startNow] true → sesi baru langsung dimulai sebagai live
class SessionFormPage extends StatefulWidget {
  final LiveSession? session;
  final bool startNow;

  const SessionFormPage({super.key, this.session, this.startNow = false});

  @override
  State<SessionFormPage> createState() => _SessionFormPageState();
}

class _SessionFormPageState extends State<SessionFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _scheduleText;
  late String _category;
  DateTime? _scheduledAt;
  bool _notify = true;
  bool _sound = true;
  bool _saving = false;

  bool get _isEdit => widget.session != null;

  /// Jadwal hanya relevan untuk sesi baru (bukan "mulai sekarang")
  /// atau sesi yang masih berstatus terjadwal.
  bool get _showSchedule =>
      !widget.startNow &&
      (widget.session == null ||
          widget.session!.status == LiveStatus.scheduled);

  @override
  void initState() {
    super.initState();
    final s = widget.session;
    _title = TextEditingController(text: s?.title ?? '');
    _desc = TextEditingController(text: s?.description ?? '');
    _category = liveCategories.contains(s?.category) ? s!.category : 'Umum';
    _scheduledAt = s?.scheduledAt;
    _notify = s?.notifyEnabled ?? true;
    _sound = s?.soundEnabled ?? true;
    _scheduleText = TextEditingController(
      text: _scheduledAt == null ? '' : formatDateTime(_scheduledAt!),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _scheduleText.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Validasi
  // ---------------------------------------------------------------------------
  String? _validateTitle(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Judul live wajib diisi.';
    if (v.length < 3) return 'Judul minimal 3 karakter.';
    if (v.length > 100) return 'Judul maksimal 100 karakter.';
    return null;
  }

  String? _validateDesc(String? value) {
    if ((value ?? '').trim().length > 500) {
      return 'Deskripsi maksimal 500 karakter.';
    }
    return null;
  }

  String? _validateSchedule(String? _) {
    if (!_showSchedule) return null;
    if (_scheduledAt == null) return 'Pilih tanggal & jam live.';
    if (_scheduledAt!.isBefore(DateTime.now())) {
      return 'Jadwal tidak boleh di waktu yang sudah lewat.';
    }
    return null;
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final initial = _scheduledAt ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
      helpText: 'Tanggal live',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Jam mulai live',
    );
    if (time == null) return;
    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _scheduleText.text = formatDateTime(_scheduledAt!);
    });
    _formKey.currentState?.validate();
  }

  // ---------------------------------------------------------------------------
  // Simpan
  // ---------------------------------------------------------------------------
  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final base = widget.session ?? const LiveSession(title: '');
    final data = base.copyWith(
      title: _title.text.trim(),
      description: _desc.text.trim(),
      category: _category,
      scheduledAt: _showSchedule ? _scheduledAt : null,
      notifyEnabled: _notify,
      soundEnabled: _sound,
    );

    setState(() => _saving = true);
    final String? error;
    final String success;
    if (widget.startNow) {
      // Live dimulai di TikTok; MyStreaming menunggu konfirmasi.
      error = Get.find<LiveController>().isLive
          ? 'Masih ada live yang sedang berjalan.'
          : null;
      success = error == null
          ? await Get.find<TikTokLiveController>().prepare(data)
          : '';
    } else {
      error = await Get.find<SessionController>().save(data);
      success = _isEdit ? 'Perubahan disimpan.' : 'Jadwal live ditambahkan.';
    }
    if (!mounted) return;
    setState(() => _saving = false);

    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    Navigator.of(context).pop(success);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final String title;
    final String button;
    if (widget.startNow) {
      title = 'Mulai Live di TikTok';
      button = 'Buka TikTok & mulai live';
    } else if (_isEdit) {
      title = 'Edit Jadwal';
      button = 'Simpan perubahan';
    } else {
      title = 'Tambah Jadwal';
      button = 'Simpan jadwal';
    }
    final wide = Breakpoints.of(context) != DeviceKind.phone;
    InputDecoration deco(String label, IconData icon, {String? hint}) =>
        InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        );

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AppBackground(
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                wide ? 28 : 20,
                8,
                wide ? 28 : 20,
                24,
              ),
              children: [
                MaxWidth(
                  maxWidth: 640,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              IconChip(
                                icon: widget.startNow
                                    ? Icons.sensors_rounded
                                    : Icons.edit_calendar_rounded,
                                color: AppColors.blue,
                                secondColor: AppColors.purple,
                                size: 44,
                                solid: true,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  widget.startNow
                                      ? 'Live dilakukan di aplikasi TikTok. '
                                            'Isi judul yang sama seperti di TikTok.'
                                      : 'Lengkapi informasi jadwal live.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            key: const ValueKey('field-title'),
                            controller: _title,
                            maxLength: 100,
                            textInputAction: TextInputAction.next,
                            decoration: deco(
                              widget.startNow
                                  ? 'Judul live di TikTok'
                                  : 'Judul live',
                              Icons.title_rounded,
                              hint: widget.startNow
                                  ? 'Samakan dengan judul live di TikTok'
                                  : 'mis. Kajian Teknologi Informasi',
                            ),
                            validator: _validateTitle,
                          ),
                          if (widget.startNow)
                            const _TikTokInfo()
                          else ...[
                            const SizedBox(height: 8),
                            DropdownButtonFormField<String>(
                              initialValue: _category,
                              decoration: deco(
                                'Kategori',
                                Icons.category_rounded,
                              ),
                              items: [
                                for (final c in liveCategories)
                                  DropdownMenuItem(value: c, child: Text(c)),
                              ],
                              onChanged: (v) =>
                                  setState(() => _category = v ?? 'Umum'),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: const ValueKey('field-desc'),
                              controller: _desc,
                              maxLength: 500,
                              minLines: 3,
                              maxLines: 5,
                              decoration: deco(
                                'Deskripsi (opsional)',
                                Icons.notes_rounded,
                              ),
                              validator: _validateDesc,
                            ),
                          ],
                          if (_showSchedule) ...[
                            const SizedBox(height: 8),
                            TextFormField(
                              key: const ValueKey('field-schedule'),
                              controller: _scheduleText,
                              readOnly: true,
                              onTap: _pickSchedule,
                              decoration: deco(
                                'Jadwal mulai',
                                Icons.event_rounded,
                                hint: 'Pilih tanggal & jam',
                              ),
                              validator: _validateSchedule,
                            ),
                            const SizedBox(height: 4),
                            _ReminderSwitches(
                              notify: _notify,
                              sound: _sound,
                              onNotify: (v) => setState(() => _notify = v),
                              onSound: (v) => setState(() => _sound = v),
                            ),
                          ],
                          const SizedBox(height: 24),
                          GradientButton(
                            onPressed: _saving ? null : _submit,
                            icon: widget.startNow
                                ? Icons.play_arrow_rounded
                                : Icons.save_rounded,
                            label: _saving ? 'Menyimpan…' : button,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pengaturan pengingat untuk satu jadwal: notifikasi & suara alarm.
class _ReminderSwitches extends StatelessWidget {
  final bool notify;
  final bool sound;
  final ValueChanged<bool> onNotify;
  final ValueChanged<bool> onSound;

  const _ReminderSwitches({
    required this.notify,
    required this.sound,
    required this.onNotify,
    required this.onSound,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          SwitchListTile(
            key: const ValueKey('switch-notify'),
            value: notify,
            onChanged: onNotify,
            secondary: const Icon(Icons.notifications_active_rounded),
            title: const Text('Notifikasi live'),
            subtitle: Text(
              notify
                  ? 'Hidup: pengingat masuk ke Notifikasi saat jadwal tiba'
                  : 'Mati: tidak ada pengingat',
            ),
          ),
          const Divider(height: 1),
          SwitchListTile(
            key: const ValueKey('switch-sound'),
            value: notify && sound,
            onChanged: notify ? onSound : null,
            secondary: const Icon(Icons.volume_up_rounded),
            title: const Text('Suara notifikasi'),
            subtitle: Text(
              notify && sound
                  ? 'Hidup: alarm berbunyi saat jadwal tiba'
                  : 'Mati: pengingat tanpa suara',
            ),
          ),
        ],
      ),
    );
  }
}

/// Keterangan: data selain judul mengikuti TikTok.
class _TikTokInfo extends StatelessWidget {
  const _TikTokInfo();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Deskripsi, kategori, dan pengaturan lain diatur langsung di '
              'TikTok. Setelah live di TikTok berjalan, kembali ke MyStreaming '
              'lalu tekan "Ya, sudah live".',
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
