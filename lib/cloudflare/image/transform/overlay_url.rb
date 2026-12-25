module Cloudflare
  module Image
    module Transform
      # The URL of a `draw` overlay: an http(s) URL or a path, held to the same rules as a source path.
      module OverlayUrl
        PROBLEMS = [
          [/\?/, 'a query string'],
          [/[,;()]/, 'commas, semicolons or parentheses'],
          [/@/, 'credentials or "@"'],
          [%r{\A(?://|https?:///)}i, 'a "//" prefix'],
          [/\.\./, '".." segments'],
          [/%(?!\h\h)/, 'a "%" that is not part of an encoded byte'],
          [/%(?:2[ef89c]|25|3d|[01]\h|7f)/i, 'encoded dots, slashes, brackets, commas, "=", "%" or control characters']
        ].freeze

        module_function

        # Returns the URL encoded like a source, or the value itself when it is not a string or symbol.
        def encode(setting)
          setting = setting.to_s if setting.is_a?(Symbol)
          return setting unless setting.is_a?(String)

          if setting.match?(/[\\#[:cntrl:]]/)
            raise InvalidOptionError, 'draw url must not contain backslashes, "#" or control characters'
          end

          PROBLEMS.each do |pattern, problem|
            raise InvalidOptionError, "draw url must not contain #{problem}" if setting.match?(pattern)
          end

          Source.encode(setting).tap { |encoded| check_path(encoded) }
        end

        def check_path(encoded)
          path = encoded[%r{\Ahttps?://[^/]+(/.*)\z}i, 1] || encoded
          return unless path.start_with?('/')

          source = Source.new(encoded.start_with?('/') ? path : "https://overlay.invalid#{path}")
          raise InvalidOptionError, 'draw url must be outside /cdn-cgi/' if source.reserved?
        rescue InvalidSourceError => e
          raise InvalidOptionError, "draw url is ambiguous. #{e.message}"
        end
      end
    end
  end
end
