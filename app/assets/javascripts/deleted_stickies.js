// The "Deleted stickies" window, which only the board's owner gets.
$(function () {
  var dialog = document.querySelector('.deletedDialog');
  if (!dialog) { return; }

  var list = $(dialog).find('.deletedList');
  var status = $(dialog).find('.deletedStatus');
  var notAllowed = 'Only the board’s owner can do this. Log in again and reload the page.';
  var failed = 'Something went wrong. Please try again.';

  var say = function (text) { status.text(text).prop('hidden', !text); };
  var sayWhenEmpty = function () {
    if (!list.children().length) { say('No deleted stickies on this board.'); }
  };
  var sayWhy = function (request) { say(request.status === 403 ? notAllowed : failed); };

  var load = function () {
    var shown = list.children('.deletedSticky').length;
    if (!shown) { say('Loading...'); }
    $.ajax({
      url: dialog.getAttribute('data-url'),
      data: { shown: shown },
      dataType: 'html',
      cache: false,
      success: function (rows) {
        list.children('.deletedMore').remove();
        say('');
        list.append(rows);
        // Dates in the reader's own time zone.
        list.find('time').each(function () {
          this.textContent = new Date(this.getAttribute('datetime')).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' });
        });
        sayWhenEmpty();
      },
      error: sayWhy
    });
  };

  $('.deletedStickiesButton').on('click', function () {
    list.empty();
    if (dialog.showModal) { dialog.showModal(); } else { dialog.setAttribute('open', ''); }
    load();
  });
  $(dialog).find('.confirmOk').on('click', function () {
    if (dialog.close) { dialog.close(); } else { dialog.removeAttribute('open'); }
  });
  list.on('click', '.deletedMore button', function () {
    $(this).prop('disabled', true).text('Loading...');
    load();
  });

  list.on('submit', '.restoreForm', function (e) {
    e.preventDefault();
    var form = $(this);
    var row = form.closest('.deletedSticky');
    var button = form.find('.restoreButton').prop('disabled', true);
    $.ajax({
      url: form.attr('action'),
      type: 'POST',
      data: form.serialize(),
      dataType: 'json',
      success: function (point) {
        // Keep the keyboard on the list: go to the next sticky's button, or to Done after the last.
        var next = row.next('.deletedSticky').add(row.prev('.deletedSticky')).first().find('.restoreButton');
        row.remove();
        say('Restored to the board.');
        (next.length ? next : $(dialog).find('.confirmOk')).trigger('focus');
        if (!list.children('.deletedSticky').length && list.children('.deletedMore').length) { load(); }
        $(document).trigger('sticky:restored', [point]);
        $a.trackEvent('point', 'restore', point.id);
      },
      error: function (request) {
        button.prop('disabled', false);
        if (request.status === 404) {
          row.remove();
          say('That sticky is already back on the board.');
        } else {
          sayWhy(request);
        }
      }
    });
  });
});
