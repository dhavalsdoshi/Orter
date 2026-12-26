// "Not now" hides the prompt to log in and own a board for a week, in this browser.
// Each board has its own prompt, and so does the create form.
$(function () {
  var prompt = document.querySelector('.ownBoard');
  if (!prompt) { return; }
  var WEEK = 7 * 24 * 60 * 60 * 1000;
  var key = 'ownBoardLater-' + prompt.getAttribute('data-prompt');
  // Storage can be switched off in the browser; the prompt then comes back on the next visit.
  try {
    var hiddenAt = Number(window.localStorage.getItem(key));
    if (hiddenAt && Date.now() - hiddenAt < WEEK) { prompt.hidden = true; }
  } catch (e) { /* keep showing it */ }
  $(prompt).find('.ownBoardLater').on('click', function () {
    prompt.hidden = true;
    try { window.localStorage.setItem(key, String(Date.now())); } catch (e) { /* hidden until the page reloads */ }
  });
});
