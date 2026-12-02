import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/settings_service.dart';
import '../theme/app_theme.dart';

/// Rental agreements for the active property: dates, deposit, police
/// verification, notes, and expiry reminders.
class AgreementsScreen extends StatefulWidget {
  const AgreementsScreen({super.key});

  @override
  State<AgreementsScreen> createState() => _AgreementsScreenState();
}

class _AgreementsScreenState extends State<AgreementsScreen> {
  List<Agreement> _agreements = const [];
  Map<int, String> _roomNames = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final pid = AppSettings.instance.activePropertyId;
    final list = await DBHelper.instance.getAgreements(propertyId: pid);
    final rooms = await DBHelper.instance.getRooms(propertyId: pid);
    if (!mounted) return;
    setState(() {
      _agreements = list;
      _roomNames = {for (final r in rooms) r.id!: r.roomNumber};
      _loading = false;
    });
  }

  Future<void> _edit({Agreement? agreement}) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => AgreementFormScreen(agreement: agreement),
    ));
    if (saved == true) _load();
  }

  Color _expiryColor(int? days) {
    if (days == null) return AppColors.textSecondary;
    if (days < 0) return AppColors.danger;
    if (days <= 30) return AppColors.warning;
    return AppColors.success;
  }

  String _expiryLabel(Agreement a) {
    final d = a.daysToExpiry;
    if (d == null) return 'No end date';
    if (d < 0) return 'Expired ${-d} days ago';
    if (d == 0) return 'Expires today';
    return 'Expires in $d days';
  }

  @override
  Widget build(BuildContext context) {
    final expiring = _agreements
        .where((a) => (a.daysToExpiry ?? 999) <= 30)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Tenant Vault')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        backgroundColor: AppColors.gold,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Agreement'),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.gold))
          : _agreements.isEmpty
              ? Center(
                  child: Text('No Agreements Yet.',
                      style: TextStyle(color: AppColors.textSecondary)))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (expiring.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: AppColors.warning.withOpacity(0.5)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.notifications_active_outlined,
                                color: AppColors.warning),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${expiring.length} agreement(s) expiring within 30 days.',
                                style: const TextStyle(
                                    color: AppColors.warning,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    for (final a in _agreements)
                      Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.background,
                            child: Text(
                              _roomNames[a.roomId] ?? '?',
                              style: const TextStyle(
                                  color: AppColors.gold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12),
                            ),
                          ),
                          title: Text(a.tenantName.isEmpty
                              ? 'Room ${_roomNames[a.roomId] ?? ''}'
                              : a.tenantName),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _expiryLabel(a),
                                style: TextStyle(
                                    color: _expiryColor(a.daysToExpiry),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600),
                              ),
                              Row(
                                children: [
                                  Icon(
                                    a.policeVerified
                                        ? Icons.verified_user
                                        : Icons.gpp_maybe_outlined,
                                    size: 13,
                                    color: a.policeVerified
                                        ? AppColors.success
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    a.policeVerified
                                        ? 'Police verified'
                                        : 'Not verified',
                                    style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: a.deposit > 0
                              ? Text(Fmt.money(a.deposit),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))
                              : null,
                          onTap: () => _edit(agreement: a),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class AgreementFormScreen extends StatefulWidget {
  final Agreement? agreement;
  const AgreementFormScreen({super.key, this.agreement});

  @override
  State<AgreementFormScreen> createState() => _AgreementFormScreenState();
}

class _AgreementFormScreenState extends State<AgreementFormScreen> {
  bool get isEdit => widget.agreement != null;

  List<Room> _rooms = const [];
  int? _roomId;
  late final _tenant =
      TextEditingController(text: widget.agreement?.tenantName ?? '');
  late final _deposit = TextEditingController(
      text: widget.agreement == null || widget.agreement!.deposit == 0
          ? ''
          : Fmt.reading(widget.agreement!.deposit));
  late final _notes =
      TextEditingController(text: widget.agreement?.notes ?? '');
  DateTime? _start;
  DateTime? _end;
  bool _verified = false;
  late List<String> _docs =
      widget.agreement?.documents.toList() ?? <String>[];

  /// iPhone web app: there is no file system, so a document is kept inside
  /// the database as "webdoc:<file name>|<base64 bytes>".
  static const _webDocPrefix = 'webdoc:';

  static String _docName(String doc) {
    if (!doc.startsWith(_webDocPrefix)) return p.basename(doc);
    final bar = doc.indexOf('|');
    return bar < 0 ? 'document' : doc.substring(_webDocPrefix.length, bar);
  }

  static Uint8List? _webDocBytes(String doc) {
    if (!doc.startsWith(_webDocPrefix)) return null;
    final bar = doc.indexOf('|');
    if (bar < 0) return null;
    try {
      return base64Decode(doc.substring(bar + 1));
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickDocument() async {
    if (kIsWeb) {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        withData: true,
      );
      final file = result?.files.single;
      final bytes = file?.bytes;
      if (file == null || bytes == null) return;
      final name = file.name.replaceAll(RegExp(r'[;|]'), '_');
      setState(() => _docs.add('$_webDocPrefix$name|${base64Encode(bytes)}'));
      return;
    }
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      withData: false,
    );
    final src = result?.files.single.path;
    if (src == null) return;
    // Copy into app storage so it persists independently of the source.
    final docsDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${docsDir.path}/tenant_docs');
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = p.extension(src);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final dest = File('${dir.path}/doc_$stamp$ext');
    await File(src).copy(dest.path);
    setState(() => _docs.add(dest.path));
  }

  @override
  void initState() {
    super.initState();
    final a = widget.agreement;
    _roomId = a?.roomId;
    _verified = a?.policeVerified ?? false;
    _start = (a?.startDate.isNotEmpty ?? false)
        ? DateTime.tryParse(a!.startDate)
        : null;
    _end = (a?.endDate.isNotEmpty ?? false)
        ? DateTime.tryParse(a!.endDate)
        : null;
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    final rooms = await DBHelper.instance
        .getRooms(propertyId: AppSettings.instance.activePropertyId);
    if (!mounted) return;
    setState(() {
      _rooms = rooms;
      _roomId ??= rooms.isNotEmpty ? rooms.first.id : null;
    });
    // For a new agreement, pre-fill from the default room.
    if (widget.agreement == null) _autofillFromRoom(_roomId);
  }

  @override
  void dispose() {
    for (final c in [_tenant, _deposit, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? _start : _end) ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      setState(() => isStart ? _start = picked : _end = picked);
    }
  }

  /// Fills tenant name and deposit from the selected room's existing data,
  /// so the owner doesn't retype what the app already knows. For a new
  /// agreement this always reflects the currently selected room (switching
  /// rooms updates both fields). When editing an existing agreement, the
  /// saved values are kept.
  void _autofillFromRoom(int? roomId) {
    if (roomId == null) return;
    if (widget.agreement != null) return; // editing: keep saved values
    Room? room;
    for (final r in _rooms) {
      if (r.id == roomId) {
        room = r;
        break;
      }
    }
    if (room == null) return;
    _tenant.text = room.tenantName;
    _deposit.text = room.securityDeposit > 0
        ? Fmt.reading(room.securityDeposit)
        : '';
    setState(() {});
  }

  Future<void> _save() async {
    if (_roomId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a room.')));
      return;
    }
    final a = Agreement(
      id: widget.agreement?.id,
      propertyId: AppSettings.instance.activePropertyId,
      roomId: _roomId!,
      tenantName: _tenant.text.trim(),
      startDate: _start?.toIso8601String() ?? '',
      endDate: _end?.toIso8601String() ?? '',
      deposit: double.tryParse(_deposit.text.trim()) ?? 0,
      policeVerified: _verified,
      documentPaths: _docs.join(';;'),
      notes: _notes.text.trim(),
    );
    if (isEdit) {
      await DBHelper.instance.updateAgreement(a);
    } else {
      await DBHelper.instance.insertAgreement(a);
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Agreement?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure == true) {
      await DBHelper.instance.deleteAgreement(widget.agreement!.id!);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    }
  }

  String _dateLabel(DateTime? d) =>
      d == null ? 'Not set' : Fmt.date(d);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Agreement' : 'Add Agreement'),
        actions: [
          if (isEdit)
            IconButton(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<int>(
            value: _roomId,
            decoration: const InputDecoration(labelText: 'Room'),
            items: [
              for (final r in _rooms)
                DropdownMenuItem(
                    value: r.id, child: Text('Room ${r.roomNumber}')),
            ],
            onChanged: (v) {
              setState(() => _roomId = v);
              _autofillFromRoom(v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _tenant,
            decoration: const InputDecoration(labelText: 'Tenant Name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _deposit,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Security Deposit'),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Agreement Start'),
            subtitle: Text(_dateLabel(_start)),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: () => _pickDate(true),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Agreement End'),
            subtitle: Text(_dateLabel(_end)),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: () => _pickDate(false),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Police Verification Done'),
            value: _verified,
            activeColor: AppColors.gold,
            onChanged: (v) => setState(() => _verified = v),
          ),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Notes'),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Attached Documents',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              TextButton.icon(
                onPressed: _pickDocument,
                icon: const Icon(Icons.attach_file, size: 18),
                label: const Text('Attach'),
              ),
            ],
          ),
          Text(
            'Attach agreement, Aadhaar, police verification, etc. (PDF or image).',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 8),
          if (_docs.isEmpty)
            Text('No documents attached yet.',
                style:
                    TextStyle(color: AppColors.textSecondary, fontSize: 12))
          else
            ..._docs.asMap().entries.map((e) {
              final path = e.value;
              final name = _docName(path);
              final isPdf = name.toLowerCase().endsWith('.pdf');
              final webBytes = kIsWeb ? _webDocBytes(path) : null;
              return Card(
                child: ListTile(
                  dense: true,
                  leading: isPdf
                      ? const Icon(Icons.picture_as_pdf_outlined,
                          color: AppColors.danger)
                      : kIsWeb
                          ? (webBytes != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: Image.memory(webBytes,
                                      width: 40,
                                      height: 40,
                                      fit: BoxFit.cover),
                                )
                              : const Icon(Icons.image_outlined))
                      : (File(path).existsSync()
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: Image.file(File(path),
                                  width: 40, height: 40, fit: BoxFit.cover),
                            )
                          : const Icon(Icons.image_outlined)),
                  title: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _docs.removeAt(e.key)),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(isEdit ? 'Save Changes' : 'Save Documents'),
          ),
        ],
      ),
    );
  }
}
