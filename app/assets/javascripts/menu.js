// The header menus: My Boardz and Export.

// Remove a board from My Boardz.
$(document).on('click', '.removeBoardFromFav', function () {
  var boardName = this.getAttribute('data-board-name'),
      boardId = this.getAttribute('data-board-id'),
      element = this;
  $a.trackEvent('board', 'delete', boardId);
  if (confirm("Are you sure you want to delete " + boardName + " from favorite boards?")) {
    $.ajax({
      url: "/retros/" + boardId + "/remove_from_my_board.json",
      type: "POST",
      success: function () {
        element.closest('li').remove();
      },
      xhrFields: {
        withCredentials: true
      },
      error: function () {
        alert("Not able to remove the Board. Please try again. ");
      }
    });
  }
});

// Close an open menu on a click outside it, or on Escape.
$(document).on('click', function (e) {
  $('details.navMenu[open]').each(function () {
    if (!this.contains(e.target)) { this.removeAttribute('open'); }
  });
});
$(document).on('keydown', function (e) {
  if (e.key === 'Escape') { $('details.navMenu[open]').removeAttr('open'); }
});
