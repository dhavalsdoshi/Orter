// Passes changes to stickies on to the board (section.js) as they happen, and tells it when the live connection
// starts and stops. The board asks the server for changes itself whenever there is no live connection.
$(function () {
  if (!document.querySelector('meta[name="liveUpdates"]')) { return; }

  // Each change this tab makes gets a new random id, to know it by when it comes back. Others receive the id
  // too, so using one twice would show them which stickies came from the same person.
  var own = {};
  $(document).on('ajaxSend', function (e, request, settings) {
    if (settings.type === 'GET') { return; }
    var id = Array.from(window.crypto.getRandomValues(new Uint32Array(4))).map(function (n) { return n.toString(36); }).join('');
    own[id] = true;
    request.setRequestHeader('X-Change-Request', id);
  });

  var latestTurn = null;
  var checking = null;

  var missed = function (latest) {
    latestTurn = latest;
    $(document).trigger('live:missed');
  };

  // The number of the latest change: if it still isn't received after a moment, some were missed.
  // A lower number than before means that Redis restarted and began again.
  var check = function (latest) {
    if (latestTurn === null) { latestTurn = latest; }
    clearTimeout(checking);
    if (latest < latestTurn) { missed(latest); return; }
    checking = setTimeout(function () {
      if (latest > latestTurn) { missed(latest); }
    }, 2000);
  };

  $L.follow('BoardChannel', {
    connected: function () {
      latestTurn = null;
      this.perform('latest');
      $(document).trigger('live:started');
    },
    disconnected: function () {
      clearTimeout(checking);
      $(document).trigger('live:stopped');
    },
    received: function (message) {
      if ('latest' in message) { check(message.latest); return; }
      latestTurn = Math.max(latestTurn || 0, message.turn);
      message.isOwn = !!own[message.request];
      $(document).trigger('live:change', [message]);
    }
  });
});
