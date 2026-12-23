import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import 'package:url_launcher/url_launcher.dart';

import '../models/child.dart';
import '../session/children_model.dart';

class ChildrenTab extends StatelessWidget {
  const ChildrenTab({
    super.key,
    required this.model,
    required this.phone,
    required this.onSignOut,
    required this.onDeleteAccount,
    this.onRecharge,
  });
  final ChildrenModel model;
  final String? phone;
  final Future<void> Function() onSignOut;
  final Future<void> Function() onDeleteAccount;

  /// Null hides Recharge entirely (iOS builds).
  final void Function(Child)? onRecharge;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final kids = model.children;
    return RefreshIndicator(
      onRefresh: model.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 110),
        children: [
          GlassPanel(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Your children',
                      style: t.headlineSmall?.copyWith(fontSize: 28, fontWeight: FontWeight.w500, letterSpacing: -0.6),
                    ),
                    const SizedBox(width: 8),
                    if (kids != null) CountBadge(kids.length),
                    const Spacer(),
                    PopupMenuButton<String>(
                      tooltip: 'Account',
                      icon: const Icon(Icons.more_vert),
                      onSelected: (v) => switch (v) {
                        'privacy' => launchUrl(Uri.parse('${const String.fromEnvironment('API_BASE_URL')}/privacy'), mode: LaunchMode.inAppBrowserView),
                        'delete' => _confirmDelete(context),
                        _ => onSignOut(),
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'privacy', child: Text('Privacy policy')),
                        PopupMenuItem(value: 'delete', child: Text('Delete account')),
                        PopupMenuItem(value: 'out', child: Text('Sign out')),
                      ],
                    ),
                  ],
                ),
                if (phone != null)
                  Text('Linked to ${maskOwnPhone(phone!)}', style: const TextStyle(color: SdColors.muted)),
                const SizedBox(height: 16),
                if (model.error != null) ...[
                  Text(errorCopy(model.error!)),
                  const SizedBox(height: 8),
                  OutlinedButton(onPressed: model.load, child: const Text('Retry')),
                ] else if (kids == null)
                  const Center(
                    child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
                  )
                else
                  for (final c in kids)
                    Padding(padding: const EdgeInsets.only(bottom: 12), child: _ChildCard(c, onRecharge)),
                const SizedBox(height: 4),
                const Text(
                  'Calls use pack minutes first, then the ₹ balance. Video uses 2×.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: SdColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This signs you out and removes your account. Past calls stay in the school\'s call report. '
          'Your child\'s approved numbers are kept by the school.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: SdColors.signal),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await onDeleteAccount();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't delete your account. Please try again.")));
    }
  }
}

String initials(String name) =>
    name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

class _ChildCard extends StatelessWidget {
  const _ChildCard(this.child, this.onRecharge);
  final Child child;
  final void Function(Child)? onRecharge;

  @override
  Widget build(BuildContext context) {
    final c = child;
    return RaisedTile(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: SdColors.teal,
                foregroundColor: SdColors.porcelain,
                child: Text(initials(c.name), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17)),
                    Text(
                      'Std. ${c.className} · ID ${c.studentCode}',
                      style: const TextStyle(color: SdColors.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (c.lowBalance)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: SdColors.signal, borderRadius: BorderRadius.circular(999)),
                  child: const Text(
                    'Low balance',
                    style: TextStyle(color: SdColors.carbon, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Talk time left', style: TextStyle(color: SdColors.muted, fontSize: 12)),
                    // Design is drawn at 390dp; on narrower phones shrink this line rather than wrap or overflow.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '${c.talkMinutes}',
                            style: TextStyle(
                              fontSize: 44,
                              height: 1,
                              fontWeight: FontWeight.w300,
                              letterSpacing: -1.5,
                              color: c.lowBalance ? SdColors.signalText : SdColors.carbon,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'min · ${formatRupees(c.balance)}',
                            style: const TextStyle(fontSize: 15, color: SdColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (onRecharge == null)
                const SizedBox.shrink()
              else if (c.isPrimary && c.refillEnabled)
                FilledButton.icon(
                  onPressed: () => onRecharge!(c),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Recharge'),
                  style: FilledButton.styleFrom(
                    backgroundColor: SdColors.teal,
                    foregroundColor: SdColors.porcelain,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                )
              else if (c.isPrimary)
                const RecessedWell(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Recharge', style: TextStyle(fontSize: 12, height: 1.3, color: SdColors.muted)),
                      Text('unavailable', style: TextStyle(fontSize: 12, height: 1.3, color: SdColors.muted)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
