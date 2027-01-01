// Whether the board is locked, or has been deleted while this page was open. The server refuses changes to a
// locked board whatever the page does; this keeps the page from offering them.
var $B = {};

$B.isLocked = function () { return document.body.classList.contains('isLocked'); };

$B.setLocked = function (locked) {
  if ($B.isLocked() === locked) { return; }
  document.body.classList.toggle('isLocked', locked);
  $B.refresh();
};

// The parts that the stylesheet can't switch off by itself.
$B.refresh = function () {
  var locked = $B.isLocked();
  $('.points .stickyDone input').prop('disabled', locked);
  $('#largeStickyDialog textarea').prop('readonly', locked);
  $('#largeStickyDialog label').text(locked ? 'Sticky' : 'Edit sticky');
  if (locked) { $('#largeStickyDialog .show').removeClass('show'); }
};

// What was on the board goes from the screen too, as its owner may have deleted it to keep it private.
$B.showDeleted = function () {
  if (document.body.classList.contains('isDeleted')) { return; }
  document.body.classList.add('isDeleted');
  var sticky = $('#largeStickyDialog');
  if (sticky.dialog('instance')) { sticky.dialog('option', 'beforeClose', null).dialog('close'); }
  $('dialog[open]').each(function () { this.close(); });
  $('#largeStickyDialog textarea').val('');
  $('.whiteboard, .filter').remove();
  $('.boardDeletedNotice').prop('hidden', false).trigger('focus');
};

$(function () {
  $B.refresh();
  // Someone locked the board a moment ago, and this page had not heard.
  $(document).on('ajaxError', function (e, request) {
    if (request.status !== 423) { return; }
    $B.setLocked(true);
    $(document).trigger('board:refused');
  });
});
