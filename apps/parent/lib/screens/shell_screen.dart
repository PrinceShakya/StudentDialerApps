import 'package:flutter/material.dart';
import 'package:sd_core/sd_core.dart';

import '../api/parent_api.dart';
import '../models/child.dart';
import '../session/children_model.dart';
import '../session/session_controller.dart';
import 'calls_tab.dart';
import 'children_tab.dart';
import 'numbers_tab.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.api, required this.session, this.onRecharge});
  final ParentApi api;
  final SessionController session;
  final void Function(BuildContext context, Child child, ChildrenModel model)? onRecharge;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  late final _model = ChildrenModel(widget.api)..load();
  int _tab = 0;

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Widget _body() => switch (_tab) {
        1 => Padding(
            padding: const EdgeInsets.all(16),
            child: CallsTab(api: widget.api, children: _model.children ?? const []),
          ),
        2 => NumbersTab(api: widget.api, children: _model.children!.where((c) => c.isPrimary).toList()),
        _ => ChildrenTab(
            model: _model,
            phone: widget.session.phone,
            onSignOut: widget.session.signOut,
            onDeleteAccount: widget.session.deleteAccount,
            onRecharge: widget.onRecharge == null ? null : (c) => widget.onRecharge!(context, c, _model),
          ),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _model,
        builder: (context, _) {
          final tabs = [
            (Icons.family_restroom, 'Children'),
            (Icons.history, 'Calls'),
            if (_model.anyPrimary) (Icons.contact_phone_outlined, 'Numbers'),
          ];
          if (_tab >= tabs.length) _tab = 0;
          return Scaffold(
            extendBody: true,
            body: GlassBackdrop(child: _body()),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Container(
                  height: 64,
                  decoration: BoxDecoration(color: SdColors.carbon, borderRadius: BorderRadius.circular(32)),
                  child: Row(children: [
                    for (final (i, (icon, label)) in tabs.indexed)
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(32),
                          onTap: () => setState(() => _tab = i),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(icon, color: i == _tab ? SdColors.sidecar : Colors.white70),
                            Text(label,
                                style: TextStyle(
                                    color: i == _tab ? SdColors.sidecar : Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}
