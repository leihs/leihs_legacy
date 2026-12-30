# NOTE we cannot hyphenated data attributes (yet), bacause autocomplete.coffee relies on underscored data attributes
Haml::Template.options[:hyphenate_data_attrs] = false
Haml::Template.options[:escape_filter_interpolations] = false

# The :coffeescript blocks of the views take data from the request and the
# database by interpolation, mostly as JSON. The text is compiled as
# CoffeeScript after that, and in CoffeeScript `#{...}` within a double quoted
# string, as JSON uses them, is code. The views do not use the interpolation of
# CoffeeScript, so in the text to compile every `#{` comes from data: it is
# written as `\u0023{`, which reads as the same text in a string.
module CoffeeFilterDataIsText
  def render_with_options(text, compiler_options)
    super(text.gsub('#{', '\u0023{'), compiler_options)
  end
end

Haml::Filters::Coffee.singleton_class.prepend(CoffeeFilterDataIsText)
