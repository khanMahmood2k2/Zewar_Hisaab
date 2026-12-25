import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';
import '../../core/units.dart';
import '../../data/bill_repository.dart';
import '../../l10n/app_strings.dart';
import '../../models/bill.dart';
import '../../services/pocketbase_service.dart';
import '../auth/auth_screen.dart';

class AccountBackupScreen extends StatefulWidget {
  const AccountBackupScreen({super.key});

  @override
  State<AccountBackupScreen> createState() => _AccountBackupScreenState();
}

class _AccountBackupScreenState extends State<AccountBackupScreen> {
  final _repo = BillRepository();

  bool _syncBusy = false;
  String? _error;
  List<SavedBill> _bills = [];

  @override
  void initState() {
    super.initState();
    _loadBills();
  }

  Future<void> _loadBills() async {
    final bills = await _repo.all();
    if (mounted) setState(() => _bills = bills);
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

  Future<void> _syncNow() async {
    if (!PocketBaseService.instance.signedIn) return;
    final s = AppStrings.of(context);
    setState(() {
      _syncBusy = true;
      _error = null;
    });
    try {
      final summary = await PocketBaseService.instance.syncBills(_repo);
      await _loadBills();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.syncCompleteMsg(summary.uploaded, summary.downloaded),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = formatPocketBaseError(e, s));
    } finally {
      if (mounted) setState(() => _syncBusy = false);
    }
  }

  Future<void> _deleteBill(SavedBill bill) async {
    await _repo.remove(bill.id);
    if (bill.isBackedUp && PocketBaseService.instance.signedIn) {
      try {
        await PocketBaseService.instance.deleteRemoteBill(bill.remoteId!);
      } catch (_) {
        // Local record already removed.
      }
    }
    await _loadBills();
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

    return Scaffold(
      appBar: AppBar(
        title: Text(s.accountBackupTitle),
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: s.serverSettingsTitle,
              onPressed: () => showPocketBaseServerDialog(context),
              icon: const Icon(Icons.dns_outlined),
            ),
        ],
      ),
      body: ListView(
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
                        radius: 26,
                        backgroundColor: scheme.primaryContainer,
                        backgroundImage: avatarUrl != null
                            ? NetworkImage(avatarUrl.toString())
                            : null,
                        child: avatarUrl == null
                            ? Icon(Icons.person_outline, color: scheme.primary)
                            : null,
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
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (userName != null &&
                                userName.isNotEmpty &&
                                userEmail != null &&
                                userEmail.isNotEmpty)
                              Text(
                                userEmail,
                                style: Theme.of(context).textTheme.bodySmall,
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
                        onPressed: _confirmSignOut,
                        icon: const Icon(Icons.logout),
                        label: Text(s.signOut),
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
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                s.signInForBackupSub,
                                style: Theme.of(context).textTheme.bodySmall,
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
                          builder: (_) => const AuthScreen(initialSignUp: true),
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
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.savedBillsHeader(_bills.length),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              IconButton(
                tooltip: s.refresh,
                onPressed: _loadBills,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_bills.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text(s.noSavedBills)),
            )
          else
            for (final bill in _bills)
              Card(
                child: ListTile(
                  leading: Icon(
                    bill.isBackedUp
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                  ),
                  title: Text('${bill.shopName} • ${s.rs(bill.total)}'),
                  subtitle: Text(
                    '${Units.gramsToTola(bill.weightGrams).toStringAsFixed(2)} ${s.tola} '
                    '(${bill.weightGrams.toStringAsFixed(2)} g) • ${bill.karat}K • '
                    '${_formatDate(bill.createdAt)}',
                  ),
                  trailing: IconButton(
                    tooltip: s.delete,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteBill(bill),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
