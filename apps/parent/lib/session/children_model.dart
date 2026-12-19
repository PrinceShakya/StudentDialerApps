import 'package:flutter/foundation.dart';

import '../api/parent_api.dart';
import '../models/child.dart';

class ChildrenModel extends ChangeNotifier {
  ChildrenModel(this.api);
  final ParentApi api;

  List<Child>? children;
  Object? error;

  bool get anyPrimary => children?.any((c) => c.isPrimary) ?? false;

  Future<void> load() async {
    error = null;
    notifyListeners();
    try {
      children = await api.children();
    } catch (e) {
      error = e;
    }
    notifyListeners();
  }
}
