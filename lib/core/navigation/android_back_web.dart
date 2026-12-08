import 'dart:js_interop';

@JS('multiAssoWatchAndroidBack')
external JSFunction? _watchAndroidBack(JSFunction handleBack);

void Function()? watchAndroidBack(bool Function() handleBack) {
  final dispose = _watchAndroidBack((() => handleBack().toJS).toJS);
  if (dispose == null) return null;
  return () => dispose.callAsFunction();
}
