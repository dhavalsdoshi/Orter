// The last section can be a checklist: its stickies become a list of items to tick, for everyone on the board.
// Whether a section is one is kept by id, never by its title, which can be in any language.
var $K = {};

$K.isOn = function (section) { return $(section).hasClass('isChecklist'); };

// Shows a section as a checklist, or as stickies again. Nothing about the stickies themselves changes.
$K.show = function (section, on) {
  section = $(section);
  if (!section.length || $K.isOn(section) === on) { return; }
  section.toggleClass('isChecklist', on);
  section.find('.checklistButton .label').text(on ? 'Back to stickies' : 'Make checklist');
  $K.refresh(section);
  $U.packStickies(section.find('.points'));
};

// Every section at once, from the ids of those that are checklists.
$K.showAll = function (ids) {
  $('.section').each(function () {
    $K.show(this, ids.indexOf(this.id.replace('section', '')) >= 0);
  });
};

// How many items are still open, and what each sticky is to a screen reader: a button that opens it, or in a
// checklist a group of two controls, the box and the text.
$K.refresh = function (section) {
  section = $(section);
  var on = $K.isOn(section);
  var stickies = section.find('.points .sticky');
  var open = stickies.filter(function () { return this.getAttribute('data-done') !== 'true'; }).length;
  section.find('.openCount').text(on ? open + ' open' : '');
  stickies.each(function () {
    var button = { role: 'button', tabindex: '0', 'aria-haspopup': 'dialog' };
    var nothing = { role: null, tabindex: null, 'aria-haspopup': null };
    $(this).attr(on ? { role: 'group', tabindex: null, 'aria-haspopup': null } : button);
    $(this).find('.stickyText').attr(on ? button : nothing);
    // Rows are wide and low, so what counts when dragging is where the pointer is, not where the note's middle is.
    if ($(this).droppable('instance')) {
      $(this).droppable('option', 'tolerance', on ? 'pointer' : 'intersect');
      $(this).draggable('option', 'cursorAt', on ? { left: 95, top: 40 } : false);
    }
  });
};

// A short message under the section's title, for a change that was not saved.
$K.say = function (section, message) {
  var status = $(section).find('.checklistStatus').text(message);
  clearTimeout(status.data('timer'));
  status.data('timer', setTimeout(function () { status.text(''); }, 6000));
};

$K.save = function (section, path, data, success, error) {
  var board = function (name) { return encodeURIComponent($('meta[name="' + name + '"]').attr('content')); };
  // The board ignores an answer about its stickies that was on its way while this was being saved.
  $(document).trigger('checklist:saving');
  $.ajax({
    url: '/api/retros/' + board('retroId') + '/' + board('retroName') + '/sections/' + $(section).attr('id').replace('section', '') + path,
    type: 'PUT', dataType: 'json', data: data,
    success: function (result) { $(document).trigger('checklist:saving'); success(result); },
    error: error
  });
};

$K.ask = function (section) {
  var on = !$K.isOn(section);
  var title = $(section).find('.sectionTitle').text().trim();
  $C.confirm({
    title: on ? 'Turn “' + title + '” into a checklist?' : 'Turn “' + title + '” back into stickies?',
    message: on
      ? 'Its stickies become items that anyone can tick when they are done. This changes it for everyone on the board. You can turn it back at any time.'
      : 'This changes it for everyone on the board. Nothing is lost: the ticks come back if you make it a checklist again.',
    confirmText: on ? 'Make checklist' : 'Back to stickies',
    onConfirm: function () {
      $a.trackEvent('section', 'checklist');
      $K.save(section, '/checklist', { on: on }, function (result) {
        $K.show(section, result.checklist);
      }, function () {
        $K.say(section, 'Not saved. Please try again.');
      });
    }
  });
};

$K.tick = function (sticky, done) {
  var element = sticky.element;
  var section = element.parents('.section');
  var attempt = (element.data('attempt') || 0) + 1;
  // Someone may tick and untick quickly: only the answer to the last one counts.
  var isLatest = function () { return element.data('attempt') === attempt; };
  element.data('attempt', attempt);
  sticky.setDone(done);
  $a.trackEvent('point', 'tick');
  $K.save(section, '/points/' + sticky.id + '/done', { done: done }, function (point) {
    if (isLatest()) { new Sticky(element).setDone(point.done); }
  }, function () {
    if (!isLatest()) { return; }
    new Sticky(element).setDone(!done);
    $K.say(section, 'Not saved. Someone may have just changed this item.');
  });
};

$(function () {
  $('.section').each(function () {
    var section = this;
    $(section).find('.checklistButton').on('click', function () { $K.ask(section); });
    // Stickies come, go and get ticked in many ways, here and from other people.
    new MutationObserver(function () { $K.refresh(section); }).observe($(section).find('.points')[0], {
      childList: true, subtree: true, attributes: true, attributeFilter: ['data-done']
    });
    $K.refresh(section);
  });
  $(document).on('change', '.points .stickyDone input', function () {
    $K.tick(new Sticky($(this).closest('.sticky')), this.checked);
  });
});
