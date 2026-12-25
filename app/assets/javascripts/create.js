// The "Create my own IdeaBoard" form on the home page.

$(function () {
  var form = $('.formContainer form');

  // Each required field carries its own message in data-message, shown under the field.
  var check = function (input) {
    var field = $(input);
    var messageId = input.id + 'Error';
    var valid = input.disabled || input.checkValidity();
    $('#' + messageId).remove();
    if (valid) {
      field.removeClass('invalid').removeAttr('aria-invalid aria-describedby');
    } else {
      field.addClass('invalid').attr({ 'aria-invalid': 'true', 'aria-describedby': messageId });
      $('<div class="fieldError" role="alert"></div>').attr('id', messageId).text(field.attr('data-message')).insertAfter(field);
    }
    return valid;
  };

  form.on('blur', 'input[required]', function () { check(this); });
  form.on('input', 'input.invalid', function () { check(this); });

  form.on('submit', function (e) {
    var firstInvalid = null;
    form.find('input[required]').each(function () {
      if (!check(this) && !firstInvalid) { firstInvalid = this; }
    });
    if (firstInvalid) {
      e.preventDefault();
      firstInvalid.focus();
      return;
    }
    $a.trackEvent('board', 'create', $('#name').val());
    $a.trackEvent('board', 'template', $('#NumberOfSections option:selected').text() + '-' + $('#NumberOfSections option:selected').val());
  });

  var boardTemplates = {
    "Pros and Cons": ["Pros", "Cons"],
    "Todos": ["Todos"],
    "Six thinking hats": ["Blue - Process", "White - Facts", "Red - feelings",
      "Green - Creativity", "Yellow - Benefits", "Black - Cautions"],
    "Star Fish Retrospective": ["Keep Doing", "Start Doing", "Stop Doing", "Less of", "More of", "Action Items"],
    "Retrospective": ["What went well", "What can be improved", "Action Items"]
  };

  // Show one title box per section. A template also fills in its section titles.
  var changeNumberOfSections = function (e) {
    var numberOfSections = $(e.currentTarget).val();
    var inputs = $('#sectionWrapper input');
    inputs.prop('disabled', false).show();
    inputs.slice(numberOfSections).prop('disabled', true).hide().each(function () { check(this); });

    var selectedSection = $(e.currentTarget).children('option:selected').text();
    if (boardTemplates[selectedSection]) {
      $.each(boardTemplates[selectedSection], function (index, sectionName) {
        inputs.eq(index).val(sectionName);
        check(inputs[index]);
      });
    }
  };

  $.each(boardTemplates, function (name, sections) {
    $('#NumberOfSections').prepend($('<option></option>').attr('value', sections.length).text(name));
  });

  // The templates are also shown as buttons, each with one coloured bar per section.
  // A button picks its option in the Sections list, so the list stays the single source of the choice.
  var colours = ['#9CCBEE', '#F7A88F', '#F6C945', '#A9D99B', '#CDB9F0', '#9FDDD2'];
  var chips = $('.formatChips');
  $('#NumberOfSections option').each(function (index, option) {
    if (!boardTemplates[option.text]) { return; }
    var bars = $('<span class="bars" aria-hidden="true"></span>');
    for (var i = 0; i < Number(option.value); i++) {
      bars.append($('<span></span>').css('background', colours[i % colours.length]));
    }
    $('<button type="button" class="formatChip" aria-pressed="false"></button>')
      .attr('data-index', index).append(bars).append(document.createTextNode(option.text))
      .on('click', function () {
        $('#NumberOfSections').prop('selectedIndex', index).trigger('change');
      })
      .appendTo(chips);
  });
  var markChosenChip = function () {
    var chosen = $('#NumberOfSections').prop('selectedIndex');
    chips.find('.formatChip').each(function () {
      this.setAttribute('aria-pressed', String(Number(this.getAttribute('data-index')) === chosen));
    });
  };

  // Start on the Retrospective template, which most teams use.
  $('#NumberOfSections option').filter(function () { return this.text === 'Retrospective'; }).prop('selected', true);

  $('#NumberOfSections').on('change', changeNumberOfSections).on('change', markChosenChip).trigger('change');

  // The form is at the foot of the page: when creating failed, bring its error into view.
  if ($('#create .error').length) {
    var card = document.getElementById('create');
    card.scrollIntoView({ block: 'start' });
    card.focus({ preventScroll: true });
  }
});
