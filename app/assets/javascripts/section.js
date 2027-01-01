var Section = function (section) {
  this.id = section.attr('id').replace('section', '');
  this.stickies = [];
};

Section.prototype.addSticky = function (stickyText, boardId, boardName) {
  var thisSection = this;
  $a.trackEvent('point', 'create');
  $.ajax({
    url: "/api/retros/" + encodeURIComponent(boardId) + "/" + encodeURIComponent(boardName) + "/sections/" + encodeURIComponent(thisSection.id) + "/points",
    data: {
      point: {
        message: stickyText
      }
    },
    type: "POST",
    success: function (result) {
      thisSection.attachSticky(result, 'peel');
    },
    error: function (request) {
      // The board has just been locked: give the text back, so that it isn't lost.
      var box = thisSection.getDom().find('.addStickyForm textarea');
      if (request.status === 423 && !box.val()) { box.val(stickyText); }
    }
  });
};

Section.prototype.attachSticky = function (point, animation) {
  if ($('#section' + point.section_id + ' #point' + point.id).length > 0) { return; } // already shown
  var sticky = Sticky.createFrom(point.message, point.votes_count, point.id, point.done);
  sticky.attachTo(point.section_id, animation);
  this.stickies.push(sticky);
};

Section.prototype.getDom = function () {
  return $('#section' + this.id);
};

Section.prototype.setupEvents = function () {
  var thisSection = this;
  var addStickyForm = this.getDom().find('.addStickyForm');
  var textInputArea = addStickyForm.find('textarea');

  var addStickyTo = function (stickyText, boardId, boardName) {
    if (stickyText.length > 0 && !$B.isLocked()) {
      $('.stickyText').val("");
      thisSection.addSticky(stickyText, boardId, boardName);
    }
  };
  var addFromTextArea = function (textArea) {
    addStickyTo(String($(textArea).val()).trim(), textArea.getAttribute('data-board-id'), textArea.getAttribute('data-board-name'));
  };

  // The Add button adds what was typed, or puts the cursor in the box when it is empty.
  addStickyForm.on('submit', function (e) {
    e.preventDefault();
    if (String(textInputArea.val()).trim().length === 0) {
      textInputArea.trigger('focus');
      return;
    }
    addFromTextArea(textInputArea.get(0));
  });

  // Enter adds the sticky, Escape clears the box. Leaving the box also adds what was typed.
  textInputArea.on('keydown', function (e) {
    if (e.originalEvent && e.originalEvent.isComposing) { return; }
    if (e.key === 'Enter') {
      e.preventDefault();
      addFromTextArea(this);
      return;
    }
    if (e.key === 'Escape') {
      $(this).val('').trigger('blur');
    }
  });
  textInputArea.on('blur', function () {
    addFromTextArea(this);
  });
};

var Ideaboardz = function () {
  var that = this;
  var sections = [];
  this.init = function () {
    fillSectionsAndAttachEvents();
    that.refreshSections();
  };

  var fillSectionsAndAttachEvents = function () {
    $('.section').each(function () {
      var sectionObject = new Section($(this));
      sectionObject.setupEvents();
      sections.push(sectionObject);
    });
  };

  var findSectionBy = function (id) {
    return sections.find(function (section) {
      return section.id == id;
    });
  };

  // Stickies already on the board when it opens appear without animation; later ones from others pop in.
  var firstLoad = true;
  var displaySectionPoints = function (data) {
    if (data) {
      removePointHtmlIfNotInData(data);
    }
    (data || []).forEach(function (point) {
      if (!isAlreadyExisting(point)) {
        var section = findSectionBy(point.section_id);
        if (section) { section.attachSticky(point, firstLoad ? null : 'pop'); }
      } else {
        updateSticky(point);
      }
    });

    firstLoad = false;
    $U.filterStickies();
    $U.sortStickies();
  };

  // Puts back a sticky the owner has just restored, without waiting for the next refresh.
  this.showRestored = function (point) {
    var section = findSectionBy(point.section_id);
    if (!section || isAlreadyExisting(point)) { return; }
    section.attachSticky(point, 'pop');
    $U.filterStickies();
    $U.sortStickies();
  };

  // Stop asking the server for changes while the tab is hidden.
  var shouldPoll = true;
  document.addEventListener('visibilitychange', function () {
    shouldPoll = !document.hidden;
  });

  var allPointsOnBoard = function () {
    return $('.points .sticky').get().map(function (dom) {
      return new Sticky($(dom));
    });
  };

  var updateSticky = function (point) {
    var stickyToUpdate = allPointsOnBoard().find(function (sticky) {
      return sticky.id == point.id && sticky.sectionId() == point.section_id;
    });
    if (stickyToUpdate) { stickyToUpdate.update(point.message, point.votes_count, point.done); }
  };

  var removePointHtmlIfNotInData = function (allPointsFromServer) {
    allPointsOnBoard().filter(function (sticky) {
      return !allPointsFromServer.some(function (pointFromServer) {
        return sticky.id == pointFromServer.id && sticky.sectionId() == pointFromServer.section_id;
      });
    }).forEach(function (sticky) {
      sticky.removeFromDom();
    });
  };

  var isAlreadyExisting = function (point) {
    return $('#section' + point.section_id + ' #point' + point.id).length > 0;
  };

  // Asks for the whole board every 10 seconds. While changes come over a live connection, that is only a check
  // now and then, in case one was missed.
  var EVERY = 10 * 1000;
  var EVERY_WHILE_LIVE = 5 * 60 * 1000;
  var live = false;
  var changesSeen = 0;
  var latest = {}; // the latest change to each sticky, by its id, and to each section
  var request = 0;
  var timer = null;

  var refreshIn = function (wait) {
    clearTimeout(timer);
    if (deleted) { return; }
    timer = setTimeout(that.refreshSections, wait);
  };

  $(document).on('live:started', function () {
    live = true;
    latest = {};
    refreshIn(0); // whatever changed before it started
  }).on('live:missed', function () {
    refreshIn(0);
  }).on('live:stopped', function () {
    if (!live) { return; }
    live = false;
    refreshIn(Math.random() * EVERY); // spread out, as a restart of the server stops them all at once
  }).on('live:change', function (e, change) {
    changesSeen++;
    var id = change.board ? 'board' : change.section ? 'section' + change.section.id : change.saved ? change.saved.id : change.removed;
    if (latest[id] && change.turn < latest[id].turn) { return; } // an older message that arrived late
    latest[id] = change;
    show(change, change.isOwn);
    tidyUp();
  }).on('checklist:saving', function () {
    changesSeen++;
  }).on('board:refused', function () {
    refreshIn(500); // the page may show a change that was not saved; a sticky it deleted has left by then
  }).on('ajaxComplete', function (e, request, settings) {
    // This tab has just shown its own change from what it knew before. Others may have changed the sticky since.
    if (!live || settings.type === 'GET') { return; }
    Object.keys(latest).forEach(function (id) { show(latest[id], false); });
    tidyUp();
  });

  var show = function (change, isOwn) {
    if (change.board) {
      if (change.board.deleted) { showDeleted(); } else { $B.setLocked(change.board.locked); }
      return;
    }
    if (change.section) {
      $K.show('#section' + change.section.id, change.section.checklist);
      return;
    }
    if (change.saved) { showSaved(change.saved, isOwn); } else { removeSticky(change.removed); }
  };

  var deleted = false;
  var showDeleted = function () {
    deleted = true;
    request++; // an answer still on its way is too late
    clearTimeout(timer);
    $B.showDeleted();
  };

  var stickyOnBoard = function (id) {
    var element = $('.points #point' + id);
    return element.length ? new Sticky(element.first()) : null;
  };

  // This tab shows its own new and moved stickies itself, with their own animations.
  var showSaved = function (point, isOwn) {
    var sticky = stickyOnBoard(point.id);
    if (sticky && sticky.sectionId() === point.section_id) {
      sticky.update(point.message, point.votes_count, point.done);
      return;
    }
    var section = findSectionBy(point.section_id);
    if (isOwn || !section) { return; }
    if (sticky) { sticky.element.remove(); }
    section.attachSticky(point, sticky ? 'land' : 'pop');
  };

  var removeSticky = function (id) {
    var sticky = stickyOnBoard(id);
    if (sticky) { sticky.removeFromDom(); }
  };

  var tidying = null;
  var tidyUp = function () {
    clearTimeout(tidying);
    tidying = setTimeout(function () {
      $U.filterStickies();
      $U.sortStickies();
    }, 50);
  };

  this.refreshSections = function (attempt) {
    if (shouldPoll) {
      var thisRequest = ++request;
      var seenBefore = changesSeen;
      var retroId = $('meta[name="retroId"]').attr('content');
      var retroName = $('meta[name="retroName"]').attr('content');
      $.ajax({
        url: "/retros/" + encodeURIComponent(retroName) + "/" + retroId + "/points.json",
        dataType: 'json',
        success: function (data, status, response) {
          if (thisRequest !== request) { return; }
          // A live change that arrived meanwhile may not be in this answer, so ask again.
          if (changesSeen !== seenBefore && (attempt || 0) < 3) {
            that.refreshSections((attempt || 0) + 1);
            return;
          }
          if (changesSeen === seenBefore) { latest = {}; }
          var checklists = response.getResponseHeader('X-Checklists');
          if (checklists !== null) { $K.showAll(checklists.split(',')); }
          var locked = response.getResponseHeader('X-Board-Locked');
          if (locked !== null) { $B.setLocked(locked === 'true'); }
          displaySectionPoints(data);
          refreshIn(live ? EVERY_WHILE_LIVE : EVERY);
        },
        error: function (response) {
          if (thisRequest !== request) { return; }
          if (response.status === 404) { showDeleted(); } else { refreshIn(15000); }
        },
        timeout: 9000
      });
    } else {
      refreshIn(EVERY);
    }
  };
};

$(function () {
  var ideaBoardz = new Ideaboardz();
  ideaBoardz.init();
  $(document).on('sticky:restored', function (e, point) { ideaBoardz.showRestored(point); });

  $('#largeStickyDialog').dialog({
    autoOpen: false,
    width: Math.min(460, $(window).width() - 24),
    height: 'auto',
    modal: true,
    resizable: false,
    closeOnEscape: true,
    closeText: 'Close',
    open: function () {
      $(this).closest('.ui-dialog').find('.ui-dialog-titlebar-close').addClass('stickyClose');
      $('.ui-widget-overlay').on('click', function () {
        $('#largeStickyDialog').dialog('close');
      });
    }
  });

  $U.watchPacking();
  $('#sortBy').on('change', $U.sortStickies).trigger('change');
  $('#sortBy').on('change', function () {
    $a.trackEvent('board', 'sort', $('#sortBy').val());
  });
  $('#search').on('keyup input', $U.filterStickies);
  $('#search').on('blur', function () {
    var searchTerm = $('#search').val();
    if (searchTerm.length > 0) $a.trackEvent('board', 'search');
  });
  $('#retro_section_id').on('change', $U.filterSection).trigger('change');
  $('#retro_section_id').on('change', function () {
    $a.trackEvent('board', 'filter');
  });

  // Drop a sticky on another section to move it there.
  $('.section').droppable({
    accept: function (element) {
      return $(this).attr('id') != $(element).parents('.section').attr('id');
    },
    classes: { 'ui-droppable-hover': 'ui-state-highlight' },
    drop: function (event, ui) {
      var sticky = new Sticky(ui.draggable);
      $a.trackEvent('point', 'move');
      sticky.moveTo(new Section($(this)));
    }
  });
});
