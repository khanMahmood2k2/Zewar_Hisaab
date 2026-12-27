import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import '../../core/units.dart';
import '../../data/bill_repository.dart';
import '../../l10n/app_strings.dart';
import '../../models/bill.dart';
import '../../services/pocketbase_service.dart';
import '../auth/auth_screen.dart';
import '../bill_check/bill_check_screen.dart';
import 'edit_profile_screen.dart';

class AccountBackupScreen extends StatefulWidget {
  const AccountBackupScreen({super.key});

  @override
  State<AccountBackupScreen> createState() => _AccountBackupScreenState();
}

class _AccountBackupScreenState extends State<AccountBackupScreen> {
  late final _repo = PocketBaseService.instance.billRepository;
  int _guestCount = 0;
  String _query = '';

  bool _syncBusy = false;
  String? _error;
  List<SavedBill> _bills = [];

  @override
  void initState() {
    super.initState();
    _loadBills().then((_) {
      if (mounted && _repo.owner != null) _syncNow(silent: true);
    });
  }

  Future<void> _loadBills() async {
    final bills = await _repo.all();
    final guests =
        _repo.owner == null ? 0 : (await BillRepository().all()).length;
    if (mounted) {
      setState(() {
        _bills = bills;
        _guestCount = guests;
      });
    }
  }

  Future<void> _openBill([SavedBill? bill]) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => BillCheckScreen(bill: bill)));
    if (mounted) await _loadBills();
  }

  Future<void> _confirmSignOut() async {
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.signOutConfirmTitle),
        content: Text(s.signOutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.signOut),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    PocketBaseService.instance.signOut();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.signedOutMsg)));
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  Future<void> _syncNow(
      {bool silent = false, bool importGuests = false}) async {
    if (!PocketBaseService.instance.signedIn) return;
    final s = AppStrings.of(context);
    setState(() {
      _syncBusy = true;
      _error = null;
    });
    try {
      if (importGuests) await _repo.importGuestBills();
      final summary = await PocketBaseService.instance.syncBills();
      await _loadBills();
      if (mounted && !silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.syncCompleteMsg(summary.uploaded, summary.downloaded),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() => _error = formatPocketBaseError(e, s));
      }
    } finally {
      if (mounted) setState(() => _syncBusy = false);
    }
  }

  Future<void> _deleteBill(SavedBill bill) async {
    final s = AppStrings.of(context);
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text(s.deleteBill),
              content: Text('${bill.shopName} · ${s.money(bill.total)}'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(s.cancel)),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(s.delete)),
              ],
            ));
    if (confirm != true || !mounted) return;
    setState(() => _syncBusy = true);
    try {
      if (bill.remoteId != null) {
        await PocketBaseService.instance.deleteRemoteBill(bill.remoteId!);
      }
      await _repo.remove(bill.id);
      await _loadBills();
    } catch (e) {
      if (mounted) setState(() => _error = formatPocketBaseError(e, s));
    } finally {
      if (mounted) setState(() => _syncBusy = false);
    }
  }

  String _formatDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final pb = PocketBaseService.instance;
    final signedIn = pb.signedIn;
    final avatarUrl = pb.userAvatarUrl;
    final userName = pb.userName;
    final userEmail = pb.userEmail;
    final scheme = Theme.of(context).colorScheme;

    final visible = _bills
        .where((bill) => bill.shopName.toLowerCase().contains(_query))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(s.accountBackupTitle),
        actions: [
          if (signedIn)
            IconButton(
              tooltip: s.signOut,
              onPressed: _syncBusy ? null : _confirmSignOut,
              icon: const Icon(Icons.logout),
            ),
          if (kDebugMode && !signedIn)
            IconButton(
              tooltip: s.serverSettingsTitle,
              onPressed: () => showPocketBaseServerDialog(context),
              icon: const Icon(Icons.dns_outlined),
            ),
        ],
      ),
      body: RefreshIndicator(
          onRefresh: signedIn && !_syncBusy ? _syncNow : _loadBills,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (signedIn)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          CircleAvatar(
                            radius: 32,
                            backgroundColor: scheme.primaryContainer,
                            foregroundImage: avatarUrl != null
                                ? NetworkImage(avatarUrl.toString())
                                : null,
                            onForegroundImageError:
                                avatarUrl != null ? (_, __) {} : null,
                            child: Icon(Icons.person_outline,
                                color: scheme.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (userName != null && userName.isNotEmpty)
                                      ? userName
                                      : (userEmail ?? s.signedInMsg),
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                if (userName != null &&
                                    userName.isNotEmpty &&
                                    userEmail != null &&
                                    userEmail.isNotEmpty)
                                  Text(
                                    userEmail,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        ]),
                        const SizedBox(height: 14),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          FilledButton.icon(
                            onPressed: _syncBusy ? null : _syncNow,
                            icon: _syncBusy
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.cloud_sync),
                            label: Text(s.backupAndSync),
                          ),
                          OutlinedButton.icon(
                            onPressed: _syncBusy
                                ? null
                                : () async {
                                    await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) =>
                                                const EditProfileScreen()));
                                    if (mounted) setState(() {});
                                  },
                            icon: const Icon(Icons.edit_outlined),
                            label: Text(s.editProfile),
                          ),
                          if (_guestCount > 0)
                            TextButton.icon(
                              onPressed: _syncBusy
                                  ? null
                                  : () => _syncNow(importGuests: true),
                              icon: const Icon(Icons.move_to_inbox_outlined),
                              label: Text(s.importBills(_guestCount)),
                            ),
                        ]),
                      ],
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: scheme.primaryContainer,
                              child: Icon(Icons.cloud_upload_outlined,
                                  color: scheme.primary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.signInForBackupTitle,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    s.signInForBackupSub,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const AuthScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.login),
                          label: Text(s.signIn),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const AuthScreen(initialSignUp: true),
                            ),
                          ),
                          icon: const Icon(Icons.person_add_outlined),
                          label: Text(s.createAccount),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: scheme.error),
                ),
              ],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: Text(s.savedBillsHeader(_bills.length),
                        style: Theme.of(context).textTheme.titleMedium)),
                TextButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(s.newBill),
                    onPressed: _syncBusy ? null : () => _openBill()),
              ]),
              if (_bills.isEmpty)
                Card(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 28, horizontal: 20),
                        child: Column(children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 48, color: scheme.secondary),
                          const SizedBox(height: 12),
                          Text(s.noSavedBills, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                              onPressed: _syncBusy ? null : () => _openBill(),
                              child: Text(s.checkBillTitle)),
                        ])))
              else ...[
                if (_bills.length > 3 || _query.isNotEmpty)
                  Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextField(
                        decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: s.searchBills),
                        onChanged: (text) =>
                            setState(() => _query = text.trim().toLowerCase()),
                      )),
                if (visible.isEmpty) Center(child: Text(s.noMatchingBills)),
                for (final bill in visible)
                  Card(
                      child: ListTile(
                    key: ValueKey(bill.id),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                    onTap: _syncBusy ? null : () => _openBill(bill),
                    leading: CircleAvatar(
                        backgroundColor: scheme.secondaryContainer,
                        child: Text('${bill.karat}K',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: scheme.onSecondaryContainer,
                                fontSize: 13))),
                    title: Text(bill.shopName,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.money(bill.total),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(color: scheme.primary)),
                          Wrap(
                              spacing: 5,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                    bill.isBackedUp
                                        ? Icons.cloud_done_outlined
                                        : Icons.phone_android,
                                    size: 15),
                                Text(
                                    '${Units.gramsToTola(bill.weightGrams).toStringAsFixed(3)} ${s.tola} · ${_formatDate(bill.createdAt.toLocal())}'),
                              ]),
                        ]),
                    trailing: PopupMenuButton<String>(
                      enabled: !_syncBusy,
                      onSelected: (value) => value == 'delete'
                          ? _deleteBill(bill)
                          : _openBill(bill),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'view', child: Text(s.breakdown)),
                        PopupMenuItem(
                            value: 'delete',
                            child: Text(s.delete,
                                style: TextStyle(color: scheme.error))),
                      ],
                    ),
                  )),
              ],
            ],
          )),
    );
  }
}
