// The form on the "Copy this board" page.
$(function () {
  var form = $('.copyForm');
  var name = form.find('#name');
  var button = form.find('input[type=submit]');

  name.on('blur', function () { $F.check(this); });
  name.on('input', function () { if (name.hasClass('invalid')) { $F.check(this); } });

  form.on('submit', function (e) {
    if (!$F.check(name[0])) {
      e.preventDefault();
      name.trigger('focus');
      return;
    }
    if (!$R.ticked()) {
      e.preventDefault();
      return;
    }
    $a.trackEvent('board', 'copy');
    if (form.find('[name=with_open_actions]').prop('checked')) { $a.trackEvent('board', 'copy_open_actions'); }
    button.prop('disabled', true); // a second click would make a second board
  });
  // Coming back with the browser's Back button can show the page as it was left.
  $(window).on('pageshow', function () { button.prop('disabled', false); });

  // Everyone here is about to make a board, so ask for the check now. The suggested name is there to be typed over.
  $R.load();
  name.trigger('focus').trigger('select');
});
