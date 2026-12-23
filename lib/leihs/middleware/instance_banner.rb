require 'erb'

module Leihs
  module Middleware
    # Ruby counterpart of shared-clj's `leihs.core.instance-banner/wrap`:
    # when `system_and_security_settings.instance_banner_text` is set, injects
    # the banner into HTML responses and adds `X-Robots-Tag: noindex`.
    class InstanceBanner
      COLORS = {
        'red' => '#c00000',
        'orange' => '#b54708',
        'green' => '#1e7b34',
        'blue' => '#0b4f9c',
        'purple' => '#6b3fa0',
        'gray' => '#555555'
      }.freeze

      HEAD_HTML =
        '<meta name="robots" content="noindex,nofollow">' \
        '<style>@media print { #leihs-instance-banner { display: none; } }</style>'

      def initialize(app)
        @app = app
      end

      def call(env)
        status, headers, body = @app.call(env)
        settings = banner_settings
        return [status, headers, body] unless settings

        headers['X-Robots-Tag'] = 'noindex, nofollow'
        if html?(headers)
          html = +''
          body.each { |part| html << part }
          body.close if body.respond_to?(:close)
          html = inject(html, *settings)
          headers['Content-Length'] = html.bytesize.to_s if headers['Content-Length']
          body = [html]
        end
        [status, headers, body]
      end

      def self.background_color(color)
        c = color.to_s.downcase
        COLORS[c] || (c.match?(/\A#[0-9a-f]{6}\z/) ? c : COLORS['red'])
      end

      # WCAG relative luminance of a #rrggbb color.
      def self.luminance(hex)
        [1, 3, 5]
          .map { |i| hex[i, 2].to_i(16) / 255.0 }
          .map { |v| v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055)**2.4 }
          .zip([0.2126, 0.7152, 0.0722])
          .sum { |v, w| v * w }
      end

      def self.banner_html(text, color)
        bg = background_color(color)
        fg = luminance(bg) > 0.179 ? '#000' : '#fff'
        style = "background-color:#{bg};color:#{fg};" \
                'font:bold 1rem/1.5 sans-serif;' \
                'text-align:center;padding:0.25rem 1rem;' \
                'position:relative;z-index:10000;'
        %(<div id="leihs-instance-banner" role="alert" style="#{style}">) +
          "#{ERB::Util.html_escape(text)}</div>"
      end

      private

      def banner_settings
        s = SystemAndSecuritySetting.first
        text = s&.instance_banner_text.to_s.strip
        [text, s.instance_banner_color] unless text.empty?
      end

      def html?(headers)
        headers['Content-Type'].to_s.start_with?('text/html')
      end

      def inject(html, text, color)
        banner = self.class.banner_html(text, color)
        html
          .sub(/<head(\s[^>]*)?>/i) { |m| m + HEAD_HTML }
          .sub(/<body(\s[^>]*)?>/i) { |m| m + banner }
      end
    end
  end
end
