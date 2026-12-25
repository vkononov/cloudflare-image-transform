module Cloudflare
  module Image
    module Transform
      # A source image: a root-relative path or an HTTPS URL. The checks make sure the
      # source cannot be read as anything else once it is placed inside a transformation URL.
      class Source
        HOST = /[a-z0-9](?:[a-z0-9-]*[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]*[a-z0-9])?)*/i.freeze
        ABSOLUTE = %r{\Ahttps://(#{HOST})(/[^?]*)?(\?.*)?\z}i.freeze
        ENCODED_BYTE = /%([a-f0-9]{2})/i.freeze
        UNSAFE_CHARACTERS = /%[a-f0-9]{2}|[\\\x00-\x1f\x7f]/i.freeze
        DOT_SEGMENTS = %w[. ..].freeze
        RESERVED_SEGMENT = 'cdn-cgi'.freeze
        TRANSFORM_SEGMENT = 'image'.freeze
        SCHEME_LIKE = /\A[a-z][a-z0-9+.-]*:/i.freeze
        MAX_SHOWN = 100

        HOSTNAME = /\A#{HOST}\z/.freeze

        attr_reader :host, :decoded_path

        def self.hostname(value)
          return value.downcase if value.is_a?(String) && value.match?(HOSTNAME)

          raise ConfigurationError, 'Use a hostname without a scheme, port or path'
        end

        def self.encode(component)
          component.b.gsub(%r{%[a-f0-9]{2}|[^a-z0-9_.~!$&*+;=:@/?-]}i) do |character|
            character.start_with?('%') && character.size == 3 ? character : format('%%%02X', character.ord)
          end
        end

        # The URL of a `draw` overlay, encoded like a source, or the value itself when it is not a string or symbol.
        def self.overlay_url(setting)
          setting = setting.to_s if setting.is_a?(Symbol)
          return setting unless setting.is_a?(String)

          if setting.match?(/[\\#[:cntrl:]]/)
            raise InvalidOptionError, 'draw url must not contain backslashes, "#" or control characters'
          end

          encoded = encode(setting)
          path = encoded[%r{\Ahttps?://[^/]+(/.*)\z}i, 1] || encoded
          raise InvalidOptionError, 'draw url must be outside /cdn-cgi/' if reserved_overlay?(encoded, path)

          encoded
        end

        def self.reserved_overlay?(encoded, path)
          return false unless path.start_with?('/')

          new(encoded.start_with?('/') ? path : "https://overlay.invalid#{path}").reserved?
        rescue InvalidSourceError
          false
        end
        private_class_method :reserved_overlay?

        def initialize(value)
          unless value.is_a?(String) && value.encoding.ascii_compatible? && value.valid_encoding? &&
                 !value.match?(/[[:cntrl:]#]/)
            raise InvalidSourceError, "Use a root-relative path or an HTTPS URL, got #{shown(value)}"
          end

          @host, @path, @query = split(value)
          @decoded_path = decode_path(@path)
        end

        def url
          authority = "https://#{@host}" if @host
          "#{authority}#{self.class.encode(@path)}#{self.class.encode(@query)}"
        end

        def reserved?(transform_host = nil)
          return false unless segment(1).casecmp?(RESERVED_SEGMENT)

          @host.nil? || @host == transform_host || segment(2).casecmp?(TRANSFORM_SEGMENT)
        end

        private

        def segment(index)
          @decoded_path.split('/').reject(&:empty?)[index - 1].to_s.split(';', 2).first.to_s
        end

        def split(value)
          match = ABSOLUTE.match(value)
          return [match[1].downcase, match[2] || '/', match[3].to_s] if match

          raise InvalidSourceError, invalid_url_message(value) unless value.start_with?('/')

          path, separator, query = value.partition('?')
          [nil, path, separator + query]
        end

        def invalid_url_message(value)
          if value.match?(%r{\Ahttps://}i)
            'Use an HTTPS URL with an ASCII hostname (letters, digits, hyphens and dots) ' \
              "and no credentials or port, got #{shown(value)}"
          else
            "Use a root-relative path or an HTTPS URL, got #{shown(value)}"
          end
        end

        def shown(value)
          return value.inspect unless value.is_a?(String)

          (value.length > MAX_SHOWN ? "#{value[0, MAX_SHOWN]}..." : value).inspect
        end

        def decode_path(path)
          decoded = path.b.gsub(ENCODED_BYTE) { [Regexp.last_match(1).to_i(16)].pack('C') }
          message = ambiguity(decoded)
          raise InvalidSourceError, "#{message}, got #{shown(@path)}" if message

          decoded
        end

        # A first segment such as "https:" would make "/https://other.example/x.jpg"
        # read as a remote URL instead of a path on this site.
        def ambiguity(decoded)
          if decoded.start_with?('//')
            'Use a source path that does not start with "//"'
          elsif decoded.match?(UNSAFE_CHARACTERS)
            'Use a source path without double-encoded bytes, backslashes or control characters'
          elsif decoded.split('/').any? { |segment| DOT_SEGMENTS.include?(segment.split(';', 2).first.to_s) }
            'Use an unambiguous source path without dot segments'
          elsif decoded.split('/', 3)[1].to_s.match?(SCHEME_LIKE)
            'Use a source path whose first segment does not look like a URL scheme such as "https:"'
          end
        end
      end
    end
  end
end
