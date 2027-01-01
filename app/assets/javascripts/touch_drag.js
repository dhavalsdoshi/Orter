// Lets people drag stickies with a finger, so moving and merging work on phones and tablets.
//
// jQuery UI's drag and drop only listens to the mouse. Press and hold a sticky for a moment,
// then drag: this turns the touches into the mouse events jQuery UI expects. A quick swipe
// still scrolls the page and a tap still opens the sticky. While dragging near the top or
// bottom of the screen, the page scrolls so other sections can be reached.
(function () {
  if (!('ontouchstart' in window)) { return; }

  var HOLD_MS = 350;
  var MOVE_TOLERANCE = 10;
  var EDGE = 70;

  var drag = null;

  var fire = function (type, touch, target) {
    var event = new MouseEvent(type, {
      bubbles: true, cancelable: true, view: window, detail: 1, button: 0, buttons: type === 'mouseup' ? 0 : 1,
      screenX: touch.screenX, screenY: touch.screenY, clientX: touch.clientX, clientY: touch.clientY
    });
    (target || document.elementFromPoint(touch.clientX, touch.clientY) || document.body).dispatchEvent(event);
  };

  var autoScroll = function () {
    if (!drag || !drag.dragging) { return; }
    var y = drag.touch.clientY;
    var step = 0;
    if (y < EDGE) { step = -Math.ceil((EDGE - y) / 6); }
    if (y > window.innerHeight - EDGE) { step = Math.ceil((y - (window.innerHeight - EDGE)) / 6); }
    if (step !== 0) {
      window.scrollBy(0, step);
      fire('mousemove', drag.touch);
    }
    drag.frame = window.requestAnimationFrame(autoScroll);
  };

  var stop = function () {
    if (!drag) { return; }
    clearTimeout(drag.timer);
    if (drag.frame) { window.cancelAnimationFrame(drag.frame); }
    drag.sticky.classList.remove('touchLifting');
    drag = null;
  };

  document.addEventListener('touchstart', function (e) {
    stop();
    if (e.touches.length !== 1) { return; }
    var sticky = e.target.closest && e.target.closest('.points .sticky');
    if (!sticky || e.target.closest('.stickyDone') || $B.isLocked()) { return; }
    var touch = e.touches[0];
    drag = { sticky: sticky, startX: touch.clientX, startY: touch.clientY, touch: touch, dragging: false };
    drag.timer = setTimeout(function () {
      if (!drag) { return; }
      drag.dragging = true;
      sticky.classList.add('touchLifting');
      if (navigator.vibrate) { navigator.vibrate(15); }
      fire('mousedown', drag.touch, sticky);
      drag.frame = window.requestAnimationFrame(autoScroll);
    }, HOLD_MS);
  }, { passive: true });

  document.addEventListener('touchmove', function (e) {
    if (!drag) { return; }
    var touch = e.touches[0];
    if (!drag.dragging) {
      if (Math.abs(touch.clientX - drag.startX) > MOVE_TOLERANCE || Math.abs(touch.clientY - drag.startY) > MOVE_TOLERANCE) {
        stop();
      }
      return;
    }
    e.preventDefault();
    drag.touch = touch;
    drag.sticky.classList.remove('touchLifting');
    fire('mousemove', touch);
  }, { passive: false });

  var finish = function (e) {
    if (!drag) { return; }
    if (drag.dragging) {
      e.preventDefault();
      fire('mouseup', e.changedTouches[0] || drag.touch);
    }
    stop();
  };
  document.addEventListener('touchend', finish, { passive: false });
  document.addEventListener('touchcancel', finish, { passive: false });

  // A long press would otherwise open the browser's own menu.
  document.addEventListener('contextmenu', function (e) {
    if (e.target.closest && e.target.closest('.points .sticky')) { e.preventDefault(); }
  });
})();
