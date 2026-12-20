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

        HOSTNAME = /\A#{HOST}\z/.freeze

        attr_reader :host, :decoded_path

        def self.hostname(value)
          return value.downcase if value.is_a?(String) && value.match?(HOSTNAME)

          raise ConfigurationError, 'Use a hostname without a scheme, port or path'
        end

        def initialize(value)
          unless value.is_a?(String) && value.encoding.ascii_compatible? && value.valid_encoding? &&
                 !value.match?(/[[:cntrl:]#]/)
            raise InvalidSourceError, 'Use a root-relative path or an HTTPS URL'
          end

          @host, @path, @query = split(value)
          @decoded_path = decode_path(@path)
        end

        def url
          authority = "https://#{@host}" if @host
          "#{authority}#{encode(@path)}#{encode(@query)}"
        end

        def reserved?(transform_host = nil)
          return false unless segment(1).casecmp?(RESERVED_SEGMENT)

          @host.nil? || @host == transform_host || segment(2).casecmp?(TRANSFORM_SEGMENT)
        end

        private

        def segment(index)
          @decoded_path.split('/', index + 2)[index].to_s.split(';', 2).first.to_s
        end

        def split(value)
          match = ABSOLUTE.match(value)
          return [match[1].downcase, match[2] || '/', match[3].to_s] if match

          unless value.start_with?('/')
            raise InvalidSourceError, 'Use a root-relative path or an HTTPS URL without credentials or a port'
          end

          path, separator, query = value.partition('?')
          [nil, path, separator + query]
        end

        def decode_path(path)
          decoded = path.b.gsub(ENCODED_BYTE) { [Regexp.last_match(1).to_i(16)].pack('C') }
          raise InvalidSourceError, 'Use an unambiguous source path without dot segments' if ambiguous?(decoded)

          decoded
        end

        # A first segment such as "https:" would make "/https://other.example/x.jpg"
        # read as a remote URL instead of a path on this site.
        def ambiguous?(decoded)
          segments = decoded.split('/', 3)
          decoded.start_with?('//') || decoded.match?(UNSAFE_CHARACTERS) ||
            decoded.split('/').any? { |segment| DOT_SEGMENTS.include?(segment.split(';', 2).first.to_s) } ||
            segments[1].to_s.include?(':')
        end

        def encode(component)
          component.b.gsub(%r{%[a-f0-9]{2}|[^a-z0-9_.~!$&*+;=:@/?-]}i) do |character|
            character.start_with?('%') && character.size == 3 ? character : format('%%%02X', character.ord)
          end
        end
      end
    end
  end
end
