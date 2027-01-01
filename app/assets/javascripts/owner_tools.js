// The Manage board menu, which only the board's owner gets. Lock and Delete ask first, then send their form.
$(function () {
  var menu = document.querySelector('.ownerMenu');
  if (!menu) { return; }

  // Choosing something closes the menu. The focus moves to the menu's name before a window opens, because the
  // browser puts it back there when the window closes, and can't put it on a button that is no longer shown.
  menu.querySelector('.navPanel').addEventListener('click', function (e) {
    if (!e.target.closest('button[type=button]')) { return; }
    menu.querySelector('summary').focus();
    menu.removeAttribute('open');
  }, true);

  $('.lockBoardButton').on('click', function () {
    var form = this.form;
    $C.confirm({
      title: 'Lock this board?',
      message: 'Everyone with the link can still read and export it. Nobody can add, change, move, vote on or delete anything, including you, until you unlock it.',
      confirmText: 'Lock board',
      onConfirm: function () {
        $a.trackEvent('board', 'lock');
        form.submit();
      }
    });
  });

  $('.unlockBoardForm').on('submit', function () { $a.trackEvent('board', 'unlock'); });

  $('.deleteBoardButton').on('click', function () {
    var form = this.form;
    $C.confirm({
      title: 'Delete “' + form.getAttribute('data-board-name') + '”?',
      message: 'The board, its stickies, votes and deleted stickies are removed for good, for everyone. This can’t be undone. To keep a copy, cancel and export it first.',
      confirmText: 'Delete board',
      danger: true,
      onConfirm: function () {
        $a.trackEvent('board', 'delete');
        form.submit();
      }
    });
  });
});
