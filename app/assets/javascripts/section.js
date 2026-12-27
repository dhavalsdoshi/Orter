var Section = function (section) {
  this.id = section.attr('id').replace('section', '');
  this.stickies = [];
};

Section.prototype.addSticky = function (stickyText, boardId, boardName) {
  var thisSection = this;
  $a.trackEvent('point', 'create', "section-" + thisSection.id);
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
    }
  });
};

Section.prototype.attachSticky = function (point, animation) {
  var sticky = Sticky.createFrom(point.message, point.votes_count, point.id);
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
    if (stickyText.length > 0) {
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
    setTimeout(that.refreshSections, 10000);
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
    if (stickyToUpdate) { stickyToUpdate.update(point.message, point.votes_count); }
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

  this.refreshSections = function () {
    if (shouldPoll) {
      var retroId = $('meta[name="retroId"]').attr('content');
      var retroName = $('meta[name="retroName"]').attr('content');
      $.ajax({
        url: "/retros/" + encodeURIComponent(retroName) + "/" + retroId + "/points.json",
        dataType: 'json',
        success: displaySectionPoints,
        error: function () {
          setTimeout(that.refreshSections, 15000);
        },
        timeout: 9000
      });
    } else {
      setTimeout(that.refreshSections, 10000);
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
    $a.trackEvent('board', 'sortBy', $('#sortBy').val());
  });
  $('#search').on('keyup input', $U.filterStickies);
  $('#search').on('blur', function () {
    var searchTerm = $('#search').val();
    if (searchTerm.length > 0) $a.trackEvent('board', 'search', searchTerm);
  });
  $('#retro_section_id').on('change', $U.filterSection).trigger('change');
  $('#retro_section_id').on('change', function () {
    $a.trackEvent('board', 'filterSection', $('#retro_section_id option:selected').text());
  });

  // Drop a sticky on another section to move it there.
  $('.section').droppable({
    accept: function (element) {
      return $(this).attr('id') != $(element).parents('.section').attr('id');
    },
    classes: { 'ui-droppable-hover': 'ui-state-highlight' },
    drop: function (event, ui) {
      var sticky = new Sticky(ui.draggable);
      $a.trackEvent('point', 'changeSection', sticky.id);
      sticky.moveTo(new Section($(this)));
    }
  });
});
