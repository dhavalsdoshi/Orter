// The "I'm not a robot" check on the forms that make a board. Google's script is asked for only when someone starts on the form.
var $R = (function () {
  var box = document.querySelector('.captcha');
  // Without data-needed the server doesn't ask for a tick, as in development and tests.
  var form = box && box.hasAttribute('data-needed') && box.closest('form');
  var state = 'not asked for'; // then 'asked for', and 'failed' if it could not be loaded

  var load = function () {
    if (state === 'asked for') { return; }
    state = 'asked for';
    var script = document.createElement('script');
    script.src = box.getAttribute('data-src');
    script.async = true;
    script.onerror = function () { state = 'failed'; script.remove(); };
    document.head.appendChild(script);
  };

  var say = function (message) {
    var note = box.querySelector('.fieldError');
    if (note) { note.remove(); }
    if (!message) { return; }
    note = document.createElement('div');
    note.className = 'fieldError';
    note.setAttribute('role', 'alert');
    note.textContent = message;
    box.appendChild(note);
  };

  if (form) {
    ['pointerdown', 'focusin', 'input'].forEach(function (start) {
      form.addEventListener(start, function () { if (state === 'not asked for') { load(); } });
    });
    window.captchaTicked = function () { say(''); };
  }

  return {
    load: function () { if (form) { load(); } },
    // Whether the form can be sent. The server would refuse it without a tick, and what was typed would be lost.
    ticked: function () {
      if (!form) { return true; }
      var answer = form.querySelector('[name="g-recaptcha-response"]');
      if (answer && answer.value) { return true; }
      say(state === 'failed' ?
        'We could not load Google\u2019s \u201cI\u2019m not a robot\u201d check. An ad blocker may be stopping it. Allow it for this page and try again.' :
        'Please tick \u201cI\u2019m not a robot\u201d first.');
      load(); // again, if it failed
      return false;
    }
  };
})();
