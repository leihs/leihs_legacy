$.views.tags

  # the output of a tag is not encoded, the text to truncate is data
  truncate: (args...) -> $.views.converters.html(_.string.truncate.apply(@, args))
