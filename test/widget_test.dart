import 'package:flutter_test/flutter_test.dart';

import 'package:codexfy/src/controllers/app_controller.dart';

void main() {
  test('initial app state is empty and safe', () {
    final state = AppState.initial();

    expect(state.workspaces, isEmpty);
    expect(state.selectedWorkspaceId, isNull);
    expect(state.selectedThreadId, isNull);
    expect(state.dependencyReport.allGood, isFalse);
    expect(state.lastError, isNull);
  });
}
