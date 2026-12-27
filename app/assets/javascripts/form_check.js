// Checks a form field and shows its own message, from data-message, under it.
var $F = {
  check: function (input) {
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
  }
};
