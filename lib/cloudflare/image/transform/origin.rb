module Cloudflare
  module Image
    module Transform
      # A rule that says which remote sources are trusted, such as "images.example.net/uploads/".
      # A leading "*." also matches the bare domain, so "*.example.net" covers "example.net".
      class Origin
        PATTERN = %r{\A(\*\.)?(#{Source::HOST})(/[^?#]*)?\z}.freeze

        def initialize(rule)
          match = PATTERN.match(rule) if rule.is_a?(String)
          raise ConfigurationError, 'Use a hostname with an optional wildcard and path prefix' unless match

          @wildcard = !match[1].nil?
          @host = match[2].downcase
          @prefix = Source.new(match[3]).decoded_path.chomp('/') if match[3]
        rescue InvalidSourceError => e
          raise ConfigurationError, e.message
        end

        def allows?(source)
          host_matches?(source.host) && path_matches?(source.decoded_path)
        end

        private

        def host_matches?(host)
          return false unless host

          host == @host || (@wildcard && host.end_with?(".#{@host}"))
        end

        def path_matches?(path)
          @prefix.nil? || path == @prefix || path.start_with?("#{@prefix}/")
        end
      end
    end
  end
end
