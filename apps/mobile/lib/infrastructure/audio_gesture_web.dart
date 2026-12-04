import 'dart:js_interop';

@JS('document.addEventListener')
external void _add(String type, JSFunction listener, bool capture);
@JS('document.removeEventListener')
external void _remove(String type, JSFunction listener, bool capture);

extension type _TrustedEvent(JSObject _) implements JSObject {
  external bool get isTrusted;
}

/// Capture actual browser activation before Flutter accessibility elements
/// handle it. Synthetic clicks do not unlock autoplay. One-shot and disposable.
void Function() observeAudioGestures(void Function() onGesture) {
  var removed = false;
  late final JSFunction callback;
  void remove() {
    if (removed) return;
    removed = true;
    for (final type in ['pointerdown', 'keydown', 'click']) {
      _remove(type, callback, true);
    }
  }

  callback = ((JSObject event) {
    if (!removed && _TrustedEvent(event).isTrusted) {
      onGesture();
      remove();
    }
  }).toJS;
  for (final type in ['pointerdown', 'keydown', 'click']) {
    _add(type, callback, true);
  }
  return remove;
}
