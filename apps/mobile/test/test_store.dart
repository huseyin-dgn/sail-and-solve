import 'package:mobile/application/local_app_store.dart';

class TestStore implements LocalAppStore {
  String? value;
  bool failRead = false;
  bool failWrite = false;
  int writes = 0;
  @override
  Future<String?> read() async {
    if (failRead) throw StateError('Read failed');
    return value;
  }

  @override
  Future<void> write(String data) async {
    if (failWrite) throw StateError('Write failed');
    value = data;
    writes++;
  }

  @override
  Future<void> remove() async {
    if (failWrite) throw StateError('Remove failed');
    value = null;
  }
}
