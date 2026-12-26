// "Not now" hides the prompt to log in and own a board, in this browser and for this board only.
$(function () {
  var prompt = document.querySelector('.ownBoard');
  if (!prompt) { return; }
  var key = 'ownBoardLater-' + prompt.getAttribute('data-board-id');
  // Storage can be switched off in the browser; the prompt then comes back on the next visit.
  try { if (window.localStorage.getItem(key)) { prompt.hidden = true; } } catch (e) { /* keep showing it */ }
  $(prompt).find('.ownBoardLater').on('click', function () {
    prompt.hidden = true;
    try { window.localStorage.setItem(key, '1'); } catch (e) { /* hidden until the page reloads */ }
  });
});
