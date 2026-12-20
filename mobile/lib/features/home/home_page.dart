import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'dart:ui';

import 'package:image_picker/image_picker.dart';

import '../../core/api/mobile_api_client.dart';
import '../../core/auth/mobile_session.dart';
import '../../core/ui/brand_glyph.dart';
import '../../core/ui/app_theme.dart';
import '../../core/ui/atmospheric_background.dart';
import '../scan/qr_scan_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.client,
    required this.session,
    required this.onLogout,
    required this.onConfigurePin,
  });

  final MobileApiClient client;
  final MobileSession session;
  final Future<void> Function() onLogout;
  final Future<void> Function() onConfigurePin;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _surface = AppColors.surface;
  static const _primary = AppColors.primary;

  int _tab = 0;
  bool _loadingToday = false;
  String? _todayError;
  List<_AttendanceRecord> _today = const [];
  List<_AttendanceRecord> _homeToday = const [];
  _HistoryPeriod _historyPeriod = _HistoryPeriod.today;
  DateTime _historyAnchor = DateTime.now();
  List<_HistoryDay> _historyDays = const [];
  bool _historyLoading = false;
  String? _historyError;
  String? _avatarUrl;
  Uint8List? _avatarBytes;
  bool _avatarUploading = false;
  DateTimeRange? _historyRange;

  @override
  void initState() {
    super.initState();
    _loadToday();
    _loadAvatar();
  }

  Future<void> _loadAvatar() async {
    try {
      final bytes = await widget.client.fetchAvatar();
      if (mounted && bytes != null) setState(() => _avatarBytes = bytes);
    } catch (_) {
      // A missing photo must not block the rest of the profile.
    }
  }

  Future<void> _loadToday() async {
    if (!widget.session.canMark) return;
    if (_loadingToday) return;
    setState(() {
      _loadingToday = true;
      _todayError = null;
    });

    try {
      final data = await widget.client.get('/marcaciones/hoy');
      final rawRecords = data['marcaciones'];
      final records = rawRecords is List
          ? rawRecords
                .whereType<Map>()
                .map(
                  (record) => _AttendanceRecord(
                    label: record['etiqueta']?.toString() ?? 'Marcación',
                    time: record['hora']?.toString() ?? '--:--',
                  ),
                )
                .toList(growable: false)
          : const <_AttendanceRecord>[];
      if (!mounted) return;
      setState(() {
        _today = records;
        _homeToday = records;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _todayError = MobileApiClient.messageFor(error));
    } finally {
      if (mounted) setState(() => _loadingToday = false);
    }
  }

  Future<void> _selectHistoryRange() async {
    final now = DateTime.now();
    final range = await showDialog<DateTimeRange>(
      context: context,
      builder: (dialogContext) {
        final base = Theme.of(dialogContext);
        return Theme(
          data: base.copyWith(
            colorScheme: base.colorScheme.copyWith(
              primary: AppColors.accentBlue,
              onPrimary: Colors.white,
              primaryContainer: const Color(0xffd9e8f7),
              onPrimaryContainer: const Color(0xff244d75),
              secondary: const Color(0xff6f9dcc),
              secondaryContainer: const Color(0xffd9e8f7),
            ),
          ),
          child: Center(
            child: SizedBox(
              width: 380,
              height: 590,
              child: MediaQuery(
                data: MediaQuery.of(dialogContext)
                    .copyWith(size: const Size(380, 590)),
                child: DateRangePickerDialog(
                  firstDate: DateTime(2024),
                  lastDate: now,
                  currentDate: now,
                  initialDateRange: _historyRange,
                  helpText: 'Rango del historial',
                  cancelText: 'Cancelar',
                  confirmText: 'Aplicar',
                ),
              ),
            ),
          ),
        );
      },
    );
    /*return showDialog<DateTimeRange>(
      context: context,
      builder: (dialogContext) => Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 40,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Rango del historial',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const BrandGlyph(
                            BrandGlyphKind.close,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _RangeChip(
                            label: 'Desde',
                            value: start == null
                                ? 'Selecciona'
                                : '${start!.day}/${start!.month}',
                            active: start != null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _RangeChip(
                            label: 'Hasta',
                            value: end == null
                                ? 'Selecciona'
                                : '${end!.day}/${end!.month}',
                            active: end != null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    CalendarDatePicker(
                      initialDate: end ?? start ?? now,
                      firstDate: DateTime(2024),
                      lastDate: now,
                      currentDate: now,
                      onDateChanged: (date) => setModalState(() {
                        if (start == null || end != null) {
                          start = date;
                          end = null;
                        } else if (date.isBefore(start!)) {
                          end = start;
                          start = date;
                        } else {
                          end = date;
                        }
                      }),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancelar'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: start != null && end != null
                              ? () => Navigator.pop(
                                  dialogContext,
                                  DateTimeRange(start: start!, end: end!),
                                )
                              : null,
                          child: const Text('Aplicar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );*/
    if (range == null || !mounted) return;
    setState(() {
      _historyRange = range;
      _historyPeriod = _HistoryPeriod.custom;
      _historyAnchor = range.start;
    });
    await _loadHistory();
  }

  Future<void> _selectHistoryRangeCompact() async {
    DateTime? start = _historyRange?.start;
    DateTime? end = _historyRange?.end;
    final now = DateTime.now();
    final range = await showDialog<DateTimeRange>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.accentBlue,
              onPrimary: Colors.white,
              primaryContainer: const Color(0xffd9e8f7),
              secondaryContainer: const Color(0xffd9e8f7),
            ),
          ),
          child: Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Rango del historial',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const BrandGlyph(
                            BrandGlyphKind.close,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _DateField(
                            label: 'Fecha de inicio',
                            value: start,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _DateField(label: 'Fecha de fin', value: end),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(fontSize: 12),
                          ),
                          icon: const BrandGlyph(
                            BrandGlyphKind.calendar,
                            color: AppColors.accentBlue,
                            size: 16,
                          ),
                          onPressed: () => refresh(() {
                            start = now;
                            end = now;
                          }),
                          label: const Text('Hoy'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(fontSize: 12),
                          ),
                          icon: const BrandGlyph(
                            BrandGlyphKind.calendar,
                            color: AppColors.accentBlue,
                            size: 16,
                          ),
                          onPressed: () => refresh(() {
                            end = now;
                            start = now.subtract(const Duration(days: 6));
                          }),
                          label: const Text('Últimos 7 días'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(fontSize: 12),
                          ),
                          icon: const BrandGlyph(
                            BrandGlyphKind.calendar,
                            color: AppColors.accentBlue,
                            size: 16,
                          ),
                          onPressed: () => refresh(() {
                            end = now;
                            start = DateTime(now.year, now.month, 1);
                          }),
                          label: const Text('Este mes'),
                        ),
                      ],
                    ),
                    CalendarDatePicker(
                      initialDate: end ?? start ?? now,
                      firstDate: DateTime(2024),
                      lastDate: now,
                      currentDate: now,
                      onDateChanged: (date) => refresh(() {
                        if (start == null || end != null) {
                          start = date;
                          end = null;
                        } else if (date.isBefore(start!)) {
                          end = start;
                          start = date;
                        } else {
                          end = date;
                        }
                      }),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancelar'),
                        ),
                        const Spacer(),
                        FilledButton(
                          onPressed: start != null && end != null
                              ? () => Navigator.pop(
                                  dialogContext,
                                  DateTimeRange(start: start!, end: end!),
                                )
                              : null,
                          child: const Text('Aplicar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (range == null || !mounted) return;
    setState(() {
      _historyRange = range;
      _historyPeriod = _HistoryPeriod.custom;
      _historyAnchor = range.start;
    });
    await _loadHistory();
  }

  String _periodLabel() {
    final range = _periodRange();
    String short(DateTime value) =>
        '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
    return _historyPeriod == _HistoryPeriod.today
        ? 'Hoy · ${short(range.start)}'
        : '${short(range.start)} – ${short(range.end)}';
  }

  DateTimeRange _periodRange() {
    final day = DateTime(
      _historyAnchor.year,
      _historyAnchor.month,
      _historyAnchor.day,
    );
    final today = DateTime.now();
    DateTime clampEnd(DateTime value) => value.isAfter(today) ? today : value;
    DateTimeRange result;
    switch (_historyPeriod) {
      case _HistoryPeriod.today:
        result = DateTimeRange(start: day, end: day);
        break;
      case _HistoryPeriod.week:
        final start = day.subtract(Duration(days: day.weekday - 1));
        result = DateTimeRange(
          start: start,
          end: clampEnd(start.add(const Duration(days: 6))),
        );
        break;
      case _HistoryPeriod.month:
        final start = DateTime(day.year, day.month, 1);
        result = DateTimeRange(
          start: start,
          end: clampEnd(DateTime(day.year, day.month + 1, 0)),
        );
        break;
      case _HistoryPeriod.custom:
        result = _historyRange ?? DateTimeRange(start: day, end: day);
        break;
    }
    // A future period can otherwise produce start > end after clamping its
    // end to today (e.g. navigating from December into January). Keep the
    // request valid and anchored to the latest available day.
    if (result.start.isAfter(result.end)) {
      return DateTimeRange(start: today, end: today);
    }
    return result;
  }

  Future<void> _loadHistory() async {
    if (!widget.session.canMark) return;
    if (_historyLoading) return;
    setState(() {
      _historyLoading = true;
      _historyError = null;
    });
    try {
      final range = _periodRange();
      final data = await widget.client.getAttendanceRange(range);
      final rawDays = data['jornadas'] ?? _groupHistoryByDate(data['marcaciones']);
      final days = rawDays is List
          ? rawDays
                .whereType<Map>()
                .map(_HistoryDay.fromJson)
                .where((day) => day.records.isNotEmpty)
                .toList()
          : <_HistoryDay>[];
      if (mounted) setState(() => _historyDays = days);
    } catch (error) {
      if (mounted)
        setState(() => _historyError = MobileApiClient.messageFor(error));
    } finally {
      if (mounted) setState(() => _historyLoading = false);
    }
  }

  List<Map<String, dynamic>> _groupHistoryByDate(Object? raw) {
    if (raw is! List) return const [];
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in raw.whereType<Map>()) {
      final date = item['fecha']?.toString();
      if (date == null || date.isEmpty) continue;
      grouped.putIfAbsent(date, () => []).add(item.cast<String, dynamic>());
    }
    return grouped.entries
        .map((entry) => {'fecha': entry.key, 'marcaciones': entry.value})
        .toList();
  }

  void _moveHistoryPeriod(int direction) {
    final today = DateTime.now();
    DateTime candidate = _historyAnchor;
    setState(() {
      switch (_historyPeriod) {
        case _HistoryPeriod.today:
          candidate = _historyAnchor.add(Duration(days: direction));
          break;
        case _HistoryPeriod.week:
          candidate = _historyAnchor.add(Duration(days: 7 * direction));
          break;
        case _HistoryPeriod.month:
          candidate = DateTime(
            _historyAnchor.year,
            _historyAnchor.month + direction,
            1,
          );
          break;
        case _HistoryPeriod.custom:
          return;
      }
      // Do not navigate into a period that has not happened yet.
      if (candidate.isAfter(today)) return;
      _historyAnchor = candidate;
    });
    _loadHistory();
  }

  Future<void> _openScanner(ScanMode mode) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => QrScanPage(client: widget.client, mode: mode),
      ),
    );
    if (result == true && mounted) {
      await _loadToday();
      if (mode == ScanMode.marcacion && mounted) setState(() => _tab = 1);
    }
  }

  Future<void> _beginScan() async {
    final canMark = widget.session.canMark;
    final canVisit = widget.session.canVisit;
    if (!canMark && !canVisit) {
      _showMessage('Tu perfil no tiene una acción de marcación habilitada.');
      return;
    }
    if (canMark && canVisit) {
      final mode = await showModalBottomSheet<ScanMode>(
        context: context,
        backgroundColor: _surface,
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '¿Qué deseas registrar?',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Escanea el código QR correspondiente a tu acción.',
                  style: TextStyle(color: Color(0xffa9bfda)),
                ),
                const SizedBox(height: 18),
                _ModeChoice(
                  glyph: BrandGlyphKind.attendance,
                  title: 'Mi asistencia',
                  detail: 'Ingreso, refrigerio o salida de turno',
                  onTap: () => Navigator.pop(sheetContext, ScanMode.marcacion),
                ),
                const SizedBox(height: 10),
                _ModeChoice(
                  glyph: BrandGlyphKind.visit,
                  title: 'Visita de supervisor',
                  detail: 'Ingreso o salida del local visitado',
                  onTap: () => Navigator.pop(sheetContext, ScanMode.visita),
                ),
              ],
            ),
          ),
        ),
      );
      if (mode != null && mounted) await _openScanner(mode);
      return;
    }
    await _openScanner(canMark ? ScanMode.marcacion : ScanMode.visita);
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _changeAvatar() async {
    if (_avatarUploading) return;
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null) return;
    if (mounted) setState(() => _avatarUploading = true);
    try {
      await widget.client.uploadAvatar(image);
      if (mounted) {
        final bytes = await image.readAsBytes();
        setState(() {
          _avatarBytes = bytes;
        });
        _showMessage('Foto actualizada correctamente.');
      }
    } catch (error) {
      if (mounted) _showMessage(MobileApiClient.messageFor(error));
    } finally {
      if (mounted) setState(() => _avatarUploading = false);
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var showCurrent = false;
    var showNext = false;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(builder: (sheetContext, setSheetState) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(sheetContext).viewInsets.bottom + 24,
        ),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Cambiar contraseña',
                style: Theme.of(sheetContext).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: current,
                obscureText: !showCurrent,
                decoration: InputDecoration(
                  labelText: 'Contraseña actual',
                  suffixIcon: IconButton(icon: Icon(showCurrent ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setSheetState(() => showCurrent = !showCurrent)),
                ),
                validator: (v) => v == null || v.isEmpty
                    ? 'Ingresa tu contraseña actual.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: next,
                obscureText: !showNext,
                decoration: InputDecoration(
                  labelText: 'Nueva contraseña',
                  suffixIcon: IconButton(icon: Icon(showNext ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setSheetState(() => showNext = !showNext)),
                ),
                validator: (v) => v == null || v.length < 7
                    ? 'Debe tener más de 6 caracteres.'
                    : null,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () async {
                  if (!(formKey.currentState?.validate() ?? false)) return;
                  try {
                    await widget.client.updatePassword(
                      current: current.text,
                      next: next.text,
                    );
                    if (sheetContext.mounted) Navigator.pop(sheetContext, true);
                  } catch (error) {
                    if (sheetContext.mounted)
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        SnackBar(
                          content: Text(MobileApiClient.messageFor(error)),
                        ),
                      );
                  }
                },
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('Guardar contraseña'),
                ),
              ),
            ],
          ),
        ),
      )),
    );
    current.dispose();
    next.dispose();
    if (saved == true && mounted)
      _showMessage('Contraseña actualizada correctamente.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: false,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.background
        : AppColors.lightBackground,
    body: Stack(
      children: [
        AtmosphericBackground(
          // Keep every tab anchored below the status bar. Centering the
          // intrinsic page made short journeys float in the middle on tall
          // phones, leaving a large empty area above the greeting.
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: SafeArea(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
                  child: switch (_tab) {
                    0 => _homeView(),
                    1 => _dayView(),
                    _ => _profileView(),
                  },
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _NavigationDock(
            activeTab: _tab,
            onTabChanged: (tab) {
              setState(() => _tab = tab);
              if (tab == 1 && _historyDays.isEmpty && !_historyLoading)
                _loadHistory();
            },
          ),
        ),
      ],
    ),
  );

  Widget _homeView() => _PageScroll(
    key: const ValueKey('home'),
    onRefresh: _loadToday,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w400, fontSize: 34),
                      children: [
                        const TextSpan(text: 'Hola, '),
                        TextSpan(
                          text: _firstName(widget.session.name),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const BrandGlyph(
                        BrandGlyphKind.calendar,
                        color: AppColors.accentBlue,
                        size: 17,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _todayLabel(),
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _UserAvatar(
              initials: _initials(widget.session.name),
              imageUrl: _avatarUrl,
              imageBytes: _avatarBytes,
              size: 44,
            ),
          ],
        ),
        const SizedBox(height: 28),
        if (widget.session.canMark || widget.session.canVisit)
          _HomeScanRow(onTap: _beginScan)
        else
          const _AccessNotice(),
        const SizedBox(height: 14),
        Divider(color: AppColors.outline.withValues(alpha: .45)),
        const SizedBox(height: 24),
        Text(
          'Mi jornada',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        if (_loadingToday && _today.isEmpty)
          const Center(child: CircularProgressIndicator())
        else if (_todayError != null)
          _RetryState(message: _todayError!, onRetry: _loadToday)
        else ...[
          _HomeRecords(records: _homeToday),
          if (_homeToday.isEmpty) const _HomeEmptyRecords(),
        ],
      ],
    ),
  );

  Widget _dayView() => KeyedSubtree(
    key: const ValueKey('day'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: _HistoryPeriodSelector(
            period: _historyPeriod,
            label: _periodLabel(),
            onChanged: (period) {
              setState(() {
                _historyPeriod = period;
                _historyRange = null;
              });
              if (period == _HistoryPeriod.custom) {
                _selectHistoryRangeCompact();
              } else {
                _loadHistory();
              }
            },
            onPrevious: () => _moveHistoryPeriod(-1),
            onNext: () => _moveHistoryPeriod(1),
            onCustom: _selectHistoryRangeCompact,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadHistory,
            color: _HomePageState._primary,
            backgroundColor: _HomePageState._surface,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 176),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!widget.session.canMark)
                    const _EmptyState(
                      glyph: BrandGlyphKind.day,
                      title: 'No hay marcaciones para mostrar',
                      detail: 'Este acceso está configurado para visitas de supervisor.',
                    )
                  else if (_historyLoading && _historyDays.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 64),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_historyError != null)
                    _RetryState(message: _historyError!, onRetry: _loadHistory)
                  else if (_historyDays.isEmpty)
                    const _EmptyState(
                      glyph: BrandGlyphKind.attendance,
                      title: 'Sin registros',
                      detail: 'No hay marcaciones en el periodo seleccionado.',
                    )
                  else
                    for (final day in _historyDays) ...[
                      _HistoryDayCard(day: day),
                      const SizedBox(height: 12),
                    ],
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _profileView() => _PageScroll(
    key: const ValueKey('profile'),
    onRefresh: () async {},
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'Mi perfil',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Funciones del perfil',
              icon: BrandGlyph(
                BrandGlyphKind.more,
                size: 24,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              onSelected: (value) {
                if (value == 'foto') _changeAvatar();
                if (value == 'password') _changePassword();
                if (value == 'pin') widget.onConfigurePin();
                if (value == 'logout') widget.onLogout();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'foto', child: Text('Cambiar foto')),
                PopupMenuItem(
                  value: 'password',
                  child: Text('Cambiar contraseña'),
                ),
                PopupMenuItem(value: 'pin', child: Text('Configurar PIN')),
                PopupMenuItem(value: 'logout', child: Text('Cerrar sesión')),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: Container(
            height: 76,
            width: 76,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xff294861)
                  : const Color(0xffdbeaf4),
              border: Border.all(color: AppColors.accentBlue, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.black.withValues(alpha: .18)
                      : const Color(0x2630475e),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: _avatarBytes != null
                ? ClipOval(
                    child: Image.memory(
                      _avatarBytes!,
                      fit: BoxFit.cover,
                      width: 76,
                      height: 76,
                    ),
                  )
                : _avatarUrl != null
                ? ClipOval(
                    child: Image.network(
                      _avatarUrl!,
                      fit: BoxFit.cover,
                      width: 76,
                      height: 76,
                    ),
                  )
                : Text(
                    _initials(widget.session.name),
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: AppColors.accentBlue,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            widget.session.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            _roleLabel(),
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.textSecondary
                  : AppColors.lightSecondary,
            ),
          ),
        ),
        const SizedBox(height: 24),
        const _SectionLabel('ACCESOS DISPONIBLES'),
        const SizedBox(height: 12),
        _AvailableAccesses(session: widget.session),
      ],
    ),
  );

  String _roleLabel() {
    if (widget.session.canMark && widget.session.canVisit) {
      return 'Colaborador y supervisor';
    }
    if (widget.session.canVisit) {
      return 'Supervisor';
    }
    if (widget.session.canMark) {
      return 'Colaborador';
    }
    return 'Usuario';
  }

  String _todayLabel() {
    const weekdays = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final now = DateTime.now();
    final day = weekdays[now.weekday - 1];
    return '${day[0].toUpperCase()}${day.substring(1)}, ${now.day} de ${months[now.month - 1]}';
  }

  String _firstName(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    return words.isEmpty || words.first.isEmpty ? value : words.first;
  }

  String _initials(String value) {
    final words = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return words.take(2).map((word) => word[0].toUpperCase()).join();
  }
}

class _PageScroll extends StatelessWidget {
  const _PageScroll({super.key, required this.child, required this.onRefresh});

  final Widget child;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: onRefresh,
    color: _HomePageState._primary,
    backgroundColor: _HomePageState._surface,
    child: SingleChildScrollView(
      // Keep an independent scroll position per tab. Without this key,
      // switching from a long history list to Profile reuses the previous
      // offset and hides the profile heading on large devices.
      key: key,
      physics: const AlwaysScrollableScrollPhysics(),
      // The dock is painted above the scroll view. Keep enough scrollable
      // breathing room so the final journey card can be brought completely
      // above the oval instead of appearing clipped behind it.
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 176),
      child: child,
    ),
  );
}

class _PrimaryScanCard extends StatelessWidget {
  const _PrimaryScanCard({required this.isSupervisor, required this.onTap});

  final bool isSupervisor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: Theme.of(context).brightness == Brightness.dark
            ? const [Color(0xff294861), Color(0xff1e3448)]
            : const [Color(0xfff5faff), Color(0xffd7e8f4)],
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.accentBlue.withValues(alpha: .42)),
      boxShadow: [
        BoxShadow(
          color: AppColors.accentBlue.withValues(alpha: .12),
          blurRadius: 26,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BrandGlyph(
                BrandGlyphKind.scan,
                size: 34,
                color: AppColors.accentBlue,
                strokeWidth: 2.1,
              ),
              const SizedBox(height: 24),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Marcar',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accentBlue,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    isSupervisor
                        ? 'Asistencia o visita'
                        : 'Registra tu asistencia',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppColors.textSecondary
                          : AppColors.lightSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.glyph,
    required this.title,
    required this.onTap,
  });

  final BrandGlyphKind glyph;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final text = dark ? AppColors.textPrimary : AppColors.lightText;
    return Material(
      color: (dark ? AppColors.surface : AppColors.lightSurface).withValues(
        alpha: .72,
      ),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandGlyph(glyph, color: AppColors.accentBlue, size: 22),
              const SizedBox(height: 24),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w500, color: text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodaySummary extends StatelessWidget {
  const _TodaySummary({
    required this.records,
    required this.loading,
    required this.onTap,
  });

  final List<_AttendanceRecord> records;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Hoy',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (loading && records.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (records.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Sin registros',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                ...records.asMap().entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _friendlyLabel(entry.value.label),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          _friendlyTime(entry.value.time),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );

  String _friendlyLabel(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map((word) => word.toLowerCase())
      .join(' ');

  String _friendlyTime(String value) =>
      value.length >= 5 ? value.substring(0, 5) : value;
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(18),
          child: Row(
            children: [
              BrandGlyph(
                BrandGlyphKind.visit,
                color: Color(0xff82edb0),
                size: 27,
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Registrar visita',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Escanea el QR del local',
                      style: TextStyle(color: Color(0xffa9bfda)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AccessNotice extends StatelessWidget {
  const _AccessNotice();

  @override
  Widget build(BuildContext context) => const _SurfaceCard(
    child: Padding(
      padding: EdgeInsets.all(20),
      child: Text(
        'Tu cuenta no tiene una modalidad de registro habilitada. Comunícate con tu administrador.',
        style: TextStyle(color: Color(0xffc8d7eb), height: 1.45),
      ),
    ),
  );
}

class _AttendanceTimeline extends StatelessWidget {
  const _AttendanceTimeline({required this.records});

  final List<_AttendanceRecord> records;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Column(
        children: [
          for (var index = 0; index < records.length; index++)
            _TimelineRow(
              record: records[index],
              isLast: index == records.length - 1,
            ),
        ],
      ),
    ),
  );
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.record, required this.isLast});

  final _AttendanceRecord record;
  final bool isLast;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 76,
    child: Row(
      children: [
        SizedBox(
          width: 28,
          child: BrandGlyph(
            _glyphFor(record.label),
            color: _colorFor(record.label, context),
            size: 23,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            record.label,
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.textPrimary
                  : AppColors.lightText,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),
        Container(
          width: 1,
          height: 30,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          color: Theme.of(context).colorScheme.outline.withValues(alpha: .35),
        ),
        Text(
          record.time,
          style: TextStyle(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.textPrimary
                : const Color(0xff315d7c),
            fontSize: 14,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );

  static BrandGlyphKind _glyphFor(String label) {
    final value = label.toLowerCase();
    if (value.contains('refrigerio')) return BrandGlyphKind.coffee;
    if (value.contains('salida')) return BrandGlyphKind.exit;
    return BrandGlyphKind.entry;
  }

  static Color _colorFor(String label, BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return dark ? AppColors.accentBlue : const Color(0xff3976b8);
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.glyph,
    required this.title,
    required this.detail,
  });

  final BrandGlyphKind glyph;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      child: Column(
        children: [
          BrandGlyph(glyph, color: const Color(0xff8fb9e9), size: 42),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xffa9bfda), height: 1.4),
          ),
        ],
      ),
    ),
  );
}

class _RetryState extends StatelessWidget {
  const _RetryState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          const BrandGlyph(
            BrandGlyphKind.refresh,
            color: Color(0xfff0b06f),
            size: 38,
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xffe4c2ad)),
          ),
          const SizedBox(height: 14),
          TextButton(onPressed: onRetry, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}

class _AvailableAccesses extends StatelessWidget {
  const _AvailableAccesses({required this.session});

  final MobileSession session;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    if (session.canMark) {
      rows.add(
        const _AccessRow(
          glyph: BrandGlyphKind.attendance,
          title: 'Marcación de asistencia',
        ),
      );
    }
    if (session.canVisit) {
      if (rows.isNotEmpty) {
        rows.add(
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outline.withValues(alpha: .35),
          ),
        );
      }
      rows.add(
        const _AccessRow(
          glyph: BrandGlyphKind.visit,
          title: 'Marcación de visitas',
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return _SurfaceCard(child: Column(children: rows));
  }
}

class _AccessRow extends StatelessWidget {
  const _AccessRow({required this.glyph, required this.title});

  final BrandGlyphKind glyph;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    child: Row(
      children: [
        BrandGlyph(
          glyph,
          color: const Color(0xff82edb0),
          size: 24,
          strokeWidth: 1.6,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ),
        Text(
          'Activo',
          style: TextStyle(
            color: const Color(0xff82edb0),
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _OutlinedAction extends StatelessWidget {
  const _OutlinedAction({
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final BrandGlyphKind glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xffffadad),
        side: const BorderSide(color: Color(0xff8f4d59)),
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          BrandGlyph(glyph, color: const Color(0xffffadad), size: 21),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    ),
  );
}

class _ModeChoice extends StatelessWidget {
  const _ModeChoice({
    required this.glyph,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final BrandGlyphKind glyph;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              BrandGlyph(glyph, color: const Color(0xff91c3ff), size: 27),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        color: Color(0xffa9bfda),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: (dark ? AppColors.surface : AppColors.lightSurface)
                .withValues(alpha: .62),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: (dark ? AppColors.outline : const Color(0xffc6d8e7))
                  .withValues(alpha: .72),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: Color(0xff8fb4dd),
      fontSize: 11,
      fontWeight: FontWeight.w800,
      letterSpacing: 1.3,
    ),
  );
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({
    required this.initials,
    this.imageUrl,
    this.imageBytes,
    this.size = 64,
  });

  final String initials;
  final String? imageUrl;
  final Uint8List? imageBytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark ? AppColors.primarySoft : const Color(0xffdceaf5),
        border: Border.all(
          color: dark ? AppColors.outline : const Color(0xffc4d8e8),
        ),
      ),
      child: imageBytes != null
          ? Image.memory(imageBytes!, fit: BoxFit.cover)
          : imageUrl == null
          ? Center(
              child: Text(
                initials,
                style: TextStyle(
                  color: dark ? AppColors.accentBlue : const Color(0xff416d9e),
                  fontSize: size * .28,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : Image.network(imageUrl!, fit: BoxFit.cover),
    );
  }
}

class _HomeScanRow extends StatelessWidget {
  const _HomeScanRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const BrandGlyph(
                BrandGlyphKind.scan,
                color: AppColors.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Marcar asistencia',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            const BrandGlyph(
              BrandGlyphKind.arrow,
              color: AppColors.textSecondary,
              size: 21,
            ),
          ],
        ),
      ),
    ),
  );
}

class _HomeRecords extends StatelessWidget {
  const _HomeRecords({required this.records});

  final List<_AttendanceRecord> records;

  @override
  Widget build(BuildContext context) {
    // Empty state is rendered once below; do not create placeholder rows
    // such as “Entrada — Sin registro” and then repeat the same message.
    if (records.isEmpty) return const SizedBox.shrink();
    final rows = records;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.surface
            : const Color(0xffebf1f8),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          for (var index = 0; index < rows.length; index++) ...[
            _HomeRecordRow(record: rows[index], pending: records.isEmpty),
            if (index != rows.length - 1)
              Divider(
                height: 1,
                color: AppColors.outline.withValues(alpha: .20),
              ),
          ],
        ],
      ),
    );
  }
}

class _HomeRecordRow extends StatelessWidget {
  const _HomeRecordRow({required this.record, required this.pending});
  final bool pending;

  final _AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final isExit = record.label.toLowerCase().contains('salida');
    final isBreak = record.label.toLowerCase().contains('refrigerio');
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            BrandGlyph(
              isBreak
                  ? BrandGlyphKind.coffee
                  : isExit
                  ? BrandGlyphKind.exit
                  : BrandGlyphKind.entry,
              color: Theme.of(context).brightness == Brightness.light
                  ? const Color(0xff285486)
                  : AppColors.accentBlue,
              size: 23,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (pending)
                    Text(
                      'Sin registro',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                ],
              ),
            ),
            Text(
              record.time.isEmpty ? '--:--' : record.time,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeEmptyRecords extends StatelessWidget {
  const _HomeEmptyRecords();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const BrandGlyph(
          BrandGlyphKind.day,
          color: AppColors.accentBlue,
          size: 19,
        ),
        const SizedBox(width: 8),
        Text(
          'Sin registros hoy',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class _NavigationDock extends StatelessWidget {
  const _NavigationDock({required this.activeTab, required this.onTabChanged});

  final int activeTab;
  final ValueChanged<int> onTabChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 76,
    child: SafeArea(
      top: false,
      child: Center(
        child: Container(
          height: 58,
          width: MediaQuery.sizeOf(context).width > 371
              ? 286
              : MediaQuery.sizeOf(context).width * .74,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color:
                (Theme.of(context).brightness == Brightness.dark
                        ? AppColors.surface
                        : AppColors.lightSurface)
                    .withValues(alpha: .88),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(
              color:
                  (Theme.of(context).brightness == Brightness.dark
                          ? AppColors.outline
                          : const Color(0xffc6d8e7))
                      .withValues(alpha: .75),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: _NavItem(
                  glyph: BrandGlyphKind.home,
                  label: 'Inicio',
                  active: activeTab == 0,
                  onTap: () => onTabChanged(0),
                ),
              ),
              Expanded(
                child: _NavItem(
                  glyph: BrandGlyphKind.day,
                  label: 'Historial',
                  active: activeTab == 1,
                  onTap: () => onTabChanged(1),
                ),
              ),
              Expanded(
                child: _NavItem(
                  glyph: BrandGlyphKind.profile,
                  label: 'Perfil',
                  active: activeTab == 2,
                  onTap: () => onTabChanged(2),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.glyph,
    required this.label,
    required this.active,
    this.enabled = true,
    required this.onTap,
  });

  final BrandGlyphKind glyph;
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = dark ? AppColors.accentBlue : const Color(0xff3f72b5);
    final color = !enabled
        ? AppColors.textMuted
        : active
        ? activeColor
        : dark
        ? AppColors.textSecondary
        : AppColors.lightSecondary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                height: 38,
                width: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? activeColor.withValues(alpha: dark ? .22 : .18)
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: BrandGlyph(glyph, color: color, size: 21),
              ),
              const SizedBox(height: 0),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _HistoryPeriod { today, week, month, custom }

class _HistoryDay {
  const _HistoryDay({required this.date, required this.records});

  final DateTime date;
  final List<_AttendanceRecord> records;

  factory _HistoryDay.fromJson(Map day) {
    final date =
        DateTime.tryParse(day['fecha']?.toString() ?? '') ?? DateTime.now();
    final raw = day['marcaciones'];
    final records = raw is List
        ? raw
              .whereType<Map>()
              .map(
                (record) => _AttendanceRecord(
                  label: record['etiqueta']?.toString() ?? 'Marcación',
                  time: record['hora']?.toString() ?? '',
                ),
              )
              .toList(growable: false)
        : const <_AttendanceRecord>[];
    return _HistoryDay(date: date, records: records);
  }
}

class _HistoryPeriodSelector extends StatelessWidget {
  const _HistoryPeriodSelector({
    required this.period,
    required this.label,
    required this.onChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onCustom,
  });
  final _HistoryPeriod period;
  final String label;
  final ValueChanged<_HistoryPeriod> onChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in _HistoryPeriod.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(switch (item) {
                    _HistoryPeriod.today => 'Hoy',
                    _HistoryPeriod.week => 'Semana',
                    _HistoryPeriod.month => 'Mes',
                    _HistoryPeriod.custom => 'Rango',
                  }),
                  selected: period == item,
                  showCheckmark: false,
                  selectedColor: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.primarySoft
                      : const Color(0xffdbeaf7),
                  backgroundColor: Colors.transparent,
                  side: BorderSide(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.outline
                        : const Color(0xffb9cfe0),
                  ),
                  labelStyle: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppColors.textPrimary
                        : const Color(0xff315d7c),
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => item == _HistoryPeriod.custom
                      ? onCustom()
                      : onChanged(item),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          IconButton(
            onPressed: period == _HistoryPeriod.custom ? null : onPrevious,
            icon: const BrandGlyph(
              BrandGlyphKind.arrow,
              color: AppColors.accentBlue,
              size: 18,
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          IconButton(
            onPressed: period == _HistoryPeriod.custom ? null : onNext,
            icon: Transform.flip(
              flipX: true,
              child: const BrandGlyph(
                BrandGlyphKind.arrow,
                color: AppColors.accentBlue,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _HistoryDayCard extends StatelessWidget {
  const _HistoryDayCard({required this.day});
  final _HistoryDay day;
  @override
  Widget build(BuildContext context) => _SurfaceCard(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '${day.date.day.toString().padLeft(2, '0')}/${day.date.month.toString().padLeft(2, '0')}/${day.date.year}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final record in day.records)
            _TimelineRow(record: record, isLast: record == day.records.last),
        ],
      ),
    ),
  );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value});

  final String label;
  final DateTime? value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.accentBlue.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(12),
      color: AppColors.accentBlue.withValues(alpha: .06),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelSmall),
        const SizedBox(height: 2),
        Text(
          value == null
              ? 'Seleccionar'
              : '${value!.day}/${value!.month}/${value!.year}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _AttendanceRecord {
  const _AttendanceRecord({required this.label, required this.time});

  final String label;
  final String time;
}
