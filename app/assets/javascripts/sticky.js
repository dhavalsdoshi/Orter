var Sticky = function (dom) {
  this.element = dom;
  this.text = String(dom.attr('data-content') || '').trim();
  this.votes = parseInt(String(dom.find('.voteCount .count').html() || '').trim(), 10);
  this.id = parseInt(dom.attr('data-id'), 10);
  this.retroId = $('meta[name="retroId"]').attr('content');
  this.retroName = $('meta[name="retroName"]').attr('content');
};

Sticky.createFrom = function (text, votes, id) {
  var encodedText = $.isHtmlEncoded(text) ? text : $.htmlEncode(text);
  var stickyTemplateHtml = $('#stickyTemplate').html();
  var addedPoint = $(stickyTemplateHtml.trim());
  addedPoint.hide()
    .attr('title', text)
    .attr('data-content', text)
    .attr('id', 'point' + id)
    .attr('data-id', id)
    .find('.stickyText').html(encodedText);
  addedPoint.find('.voteCount .count').html(votes);
  return new Sticky(addedPoint);
};

Sticky.prototype.decodedText = function () {
  return $.isHtmlEncoded(this.text) ? $.htmlDecode(this.text) : this.text;
};

Sticky.prototype.encodedText = function () {
  return $.isHtmlEncoded(this.text) ? this.text : $.htmlEncode(this.text);
};

// Merged stickies keep each part, separated by a line of dashes.
Sticky.prototype.displayText = function () {
  return this.encodedText().replace(/\n-{3,}\n/g, '<hr/>');
};

Sticky.prototype.titleText = function () {
  return this.text.replace(/\n-{3,}\n/g, ' | ');
};

Sticky.prototype.sectionId = function () {
  return parseInt(this.element.parents('.section').attr('id').replace('section', ''), 10);
};

// animation: 'peel' (you added it), 'pop' (someone else did), 'land' (moved here), or none.
Sticky.prototype.attachTo = function (sectionId, animation) {
  var thisSticky = this;

  $('#section' + sectionId + ' .points').append(this.element);
  this.element = $('#section' + sectionId + ' .points div.sticky:last');

  // Drag a sticky onto another section to move it, or onto another sticky to merge them.
  this.element.draggable({
    revert: 'invalid', scroll: false, containment: '.whiteboard', appendTo: 'body', helper: 'clone',
    start: function () { $(this).addClass('isDragSource'); },
    stop: function () { $(this).removeClass('isDragSource'); }
  }).droppable({
    classes: { 'ui-droppable-hover': 'ui-state-highlight' },
    greedy: true,
    drop: function (event, ui) {
      $a.trackEvent('point', 'merge', thisSticky.id);
      thisSticky.merge(new Sticky(ui.draggable));
    }
  }).off('click keydown').on('click', function () {
    new EditableSticky(new Sticky(thisSticky.element)).show();
  }).on('keydown', function (event) {
    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      $(this).trigger('click');
    }
  });
  this.element.show();
  this.updateDom();
  $U.animate(this.element, animation);
};

Sticky.prototype.merge = function (otherSticky) {
  var sticky = this;
  var votes = (sticky.votes || 0) + (otherSticky.votes || 0);
  // Non-breaking spaces keep the sum on one line.
  var sum = (sticky.votes || 0) + '\u00a0+\u00a0' + (otherSticky.votes || 0);
  var message = votes > 0
    ? 'Both texts go on one sticky, and their votes add up to\u00a0' + votes + ' (' + sum + ').'
    : 'Both texts go on one sticky.';
  $C.confirm({
    title: 'Merge these two stickies?',
    message: message + ' This can’t be undone.',
    notes: [
      { text: sticky.decodedText(), colour: sticky.element.parents('.section').attr('data-color'), votes: sticky.votes },
      { text: otherSticky.decodedText(), colour: otherSticky.element.parents('.section').attr('data-color'), votes: otherSticky.votes }
    ],
    joiner: '+',
    confirmText: 'Merge',
    onConfirm: function () { sticky.mergeConfirmed(otherSticky); }
  });
};

Sticky.prototype.mergeConfirmed = function (otherSticky) {
  var sticky = this;
  var originalText = this.text;
  this.text += "\n---------------\n" + otherSticky.text;
  sticky.updateDom();
  $U.animate(sticky.element, 'merge');
  this.edit({ 'message': this.text, 'oldmessage': originalText }, function () {
    otherSticky.remove();
  });
  if (otherSticky.votes > 0) {
    this.edit_vote(this.votes + otherSticky.votes, function () {});
  }
};

Sticky.prototype.moveTo = function (section) {
  var sticky = this;
  sticky.element.addClass('isMoving'); // stays dimmed until it lands in the new section
  this.edit({ 'section_id': section.id, 'oldmessage': sticky.text }, function () {
    sticky.edit_section(section.id, sticky.text);
    sticky.element.remove();
    Sticky.createFrom(sticky.text, sticky.votes, sticky.id).attachTo(section.id, 'land');
  });
};

// Short notes are set large and long ones smaller, as in the design.
Sticky.sizeFor = function (text) {
  var length = text.replace(/\n-{3,}\n/g, ' ').length;
  if (length < 18) { return 'noteXL'; }
  if (length < 34) { return 'noteL'; }
  if (length < 70) { return 'noteM'; }
  return 'noteS';
};

Sticky.prototype.updateDom = function () {
  var votes = this.votes || 0;
  this.element.find('.stickyText').html(this.displayText());
  this.element.attr('data-content', this.text);
  this.element.attr('title', this.titleText());
  this.element.removeClass('noteXL noteL noteM noteS').addClass(Sticky.sizeFor(this.decodedText()));
  this.element.find('.count').html(votes);
  this.element.find('.voteCount').attr('data-votes', votes).css('--votes', String(Math.min(votes, 6)));
};

Sticky.prototype.removeFromDom = function () {
  var element = this.element;
  $U.animateOut(element, function () {
    element.remove();
  });
};

Sticky.prototype.remove = function () {
  this.removeFromDom();
  $a.trackEvent('point', 'delete', this.id);
  $.ajax({
    url: "/api/retros/" + encodeURIComponent(this.retroId) + "/" + encodeURIComponent(this.retroName) + "/sections/" + "62637514" + "/points/" + encodeURIComponent(this.id),
    type: "DELETE",
    data: {
      message: this.text
    }
  });
};

Sticky.prototype.update = function (text, votes) {
  this.text = String(text).trim();
  if (votes) {
    this.votes = votes;
  }
  this.updateDom();
};

Sticky.prototype.edit_section = function (section_id, text) {
  this.edit({ 'section_id': section_id, 'oldmessage': text }, function () {});
};

Sticky.prototype.edit = function (value_hash, success) {
  $.ajax({
    url: "/api/retros/" + encodeURIComponent(this.retroId) + "/" + encodeURIComponent(this.retroName) + "/sections/" + "62637514" + "/points/" + encodeURIComponent(this.id),
    type: 'PUT',
    data: {
      'point': value_hash
    },
    success: function (result) {
      success(result);
    }
  });
};

Sticky.prototype.edit_vote = function (count, success) {
  var thisSticky = this;
  thisSticky.votes = count;
  $.ajax({
    url: "/api/retros/" + encodeURIComponent(this.retroId) + "/" + encodeURIComponent(this.retroName) + "/sections/" + "62637514" + "/points/" + encodeURIComponent(this.id) + "/votes",
    type: "POST",
    success: function (result) {
      thisSticky.updateDom();
      $U.animate(thisSticky.element.find('.voteCount'), 'vote');
      success(result);
    },
    error: function () {
      alert('something went wrong. Please refresh the page');
    }
  });
};
