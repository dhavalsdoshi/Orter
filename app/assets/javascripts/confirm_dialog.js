// A confirmation window in the site's style, used in place of the browser's confirm() box.
//
//   $C.confirm({
//     title: 'Delete this sticky?',
//     message: 'This can’t be undone.',
//     notes: [{ text: 'Pairing', colour: 'blue', votes: 2 }],   // optional sticky previews
//     joiner: '+',                                               // optional, shown between two previews
//     confirmText: 'Delete',
//     danger: true,                                              // red button, and Cancel gets the focus
//     onConfirm: function () { ... },
//     onCancel: function () { ... }                              // optional
//   });
//
// It uses the browser's <dialog> element, which keeps keyboard focus inside the window
// and closes on Escape. All text is inserted as text, never as HTML.
var $C = (function () {
  var dialog = null;
  var pending = null;

  var build = function () {
    dialog = document.createElement('dialog');
    dialog.className = 'confirmDialog';
    dialog.setAttribute('aria-labelledby', 'confirmTitle');
    dialog.setAttribute('aria-describedby', 'confirmMessage');
    dialog.innerHTML =
      '<form method="dialog" class="confirmBody">' +
        '<h2 id="confirmTitle" class="confirmTitle"></h2>' +
        '<div class="confirmPreview"></div>' +
        '<p id="confirmMessage" class="confirmMessage"></p>' +
        '<div class="confirmActions">' +
          '<button type="submit" value="cancel" class="confirmCancel">Cancel</button>' +
          '<button type="submit" value="confirm" class="confirmOk"></button>' +
        '</div>' +
      '</form>';
    document.body.appendChild(dialog);

    dialog.addEventListener('close', function () {
      var callbacks = pending;
      pending = null;
      if (!callbacks) { return; }
      if (dialog.returnValue === 'confirm') {
        callbacks.onConfirm();
      } else if (callbacks.onCancel) {
        callbacks.onCancel();
      }
    });
    // A click on the dimmed backdrop, outside the window, cancels.
    dialog.addEventListener('click', function (event) {
      if (event.target !== dialog) { return; }
      var box = dialog.getBoundingClientRect();
      var inside = event.clientX >= box.left && event.clientX <= box.right &&
                   event.clientY >= box.top && event.clientY <= box.bottom;
      if (!inside) { dialog.close('cancel'); }
    });
  };

  var notePreview = function (note) {
    var el = document.createElement('div');
    el.className = 'confirmNote ' + (note.colour || 'yellow');
    var text = document.createElement('div');
    text.className = 'confirmNoteText';
    // Merged stickies keep their parts on separate lines.
    text.textContent = String(note.text || '').replace(/(^|\n)-{3,}(?=\n|$)/g, '\n').replace(/\n{2,}/g, '\n').trim();
    el.appendChild(text);
    if (note.votes > 0) {
      var votes = document.createElement('div');
      votes.className = 'confirmNoteVotes';
      votes.textContent = note.votes === 1 ? '1 vote' : note.votes + ' votes';
      el.appendChild(votes);
    }
    return el;
  };

  var confirm = function (options) {
    if (!dialog) { build(); }
    // Browsers without <dialog> fall back to the old box.
    if (typeof dialog.showModal !== 'function') {
      if (window.confirm(options.title + '\n\n' + (options.message || ''))) {
        options.onConfirm();
      } else if (options.onCancel) {
        options.onCancel();
      }
      return;
    }
    if (dialog.open) { dialog.close('cancel'); }

    dialog.querySelector('.confirmTitle').textContent = options.title;
    dialog.querySelector('.confirmMessage').textContent = options.message || '';

    var preview = dialog.querySelector('.confirmPreview');
    preview.textContent = '';
    (options.notes || []).forEach(function (note, index) {
      if (index > 0 && options.joiner) {
        var joiner = document.createElement('span');
        joiner.className = 'confirmJoiner';
        joiner.setAttribute('aria-hidden', 'true');
        joiner.textContent = options.joiner;
        preview.appendChild(joiner);
      }
      preview.appendChild(notePreview(note));
    });
    preview.hidden = !(options.notes && options.notes.length);

    var ok = dialog.querySelector('.confirmOk');
    var cancel = dialog.querySelector('.confirmCancel');
    ok.textContent = options.confirmText || 'OK';
    ok.classList.toggle('isDanger', !!options.danger);

    dialog.returnValue = '';
    pending = { onConfirm: options.onConfirm, onCancel: options.onCancel };
    dialog.showModal();
    // Something that can't be undone starts on Cancel; anything else on the action itself.
    (options.danger ? cancel : ok).focus();
  };

  return { confirm: confirm };
})();

// The sticky window is a jQuery UI modal, which pulls focus back to itself when focus moves
// outside it. Let focus stay in a confirmation window opened on top of it.
if (window.jQuery && jQuery.ui && jQuery.ui.dialog) {
  jQuery.widget('ui.dialog', jQuery.ui.dialog, {
    _allowInteraction: function (event) {
      return jQuery(event.target).closest('.confirmDialog').length > 0 || this._super(event);
    }
  });
}
