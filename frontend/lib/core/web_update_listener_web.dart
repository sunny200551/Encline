import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

class WebUpdateListener {
  static web.ServiceWorker? _waitingWorker;

  static Stream<void> watchForUpdate() {
    final controller = StreamController<void>.broadcast();
    try {
      final swContainer = web.window.navigator.serviceWorker;
      swContainer.getRegistration().toDart.then((reg) {
        if (reg == null) return;
        if (reg.waiting != null) {
          _waitingWorker = reg.waiting;
          controller.add(null);
        }
        reg.addEventListener(
          'updatefound',
          ((web.Event _) {
            final installing = reg.installing;
            if (installing == null) return;
            installing.addEventListener(
              'statechange',
              ((web.Event _) {
                if (installing.state == 'installed' &&
                    swContainer.controller != null) {
                  _waitingWorker = installing;
                  controller.add(null);
                }
              }).toJS,
            );
          }).toJS,
        );
      });
    } catch (_) {}
    return controller.stream;
  }

  static void activateWaitingAndReload() {
    try {
      if (_waitingWorker != null) {
        _waitingWorker!.postMessage({'action': 'skipWaiting'}.jsify());
      }
    } catch (_) {}
    web.window.location.reload();
  }
}
