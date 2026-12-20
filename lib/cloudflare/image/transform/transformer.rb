module Cloudflare
  module Image
    module Transform
      class Transformer
        PATH_PREFIX = '/cdn-cgi/image'.freeze

        def initialize(configuration = nil, **settings)
          if configuration && !settings.empty?
            raise ConfigurationError, 'Pass either a configuration or settings, not both'
          end

          @configuration = configuration || Configuration.new
          settings.each { |key, value| apply(key, value) }
        end

        def url(source, preset: nil, **options)
          merged = @configuration.default_options.merge(preset_options(preset), Options.normalize(options)).compact
          original = resolve(source)
          @configuration.enabled ? render(original, merged) : original
        end

        private

        def apply(key, value)
          setter = :"#{key}="
          raise ConfigurationError, "Unknown setting #{key.inspect}" unless @configuration.respond_to?(setter)

          @configuration.public_send(setter, value)
        end

        def preset_options(name)
          return {} if name.nil?

          @configuration.presets.fetch(name.to_s) { raise InvalidOptionError, "Unknown preset #{name.inspect}" }
        end

        def resolve(source)
          parsed = Source.new(source)
          unless @configuration.allows?(parsed)
            raise OriginNotAllowedError, "Add #{parsed.host} to allowed_origins or use a root-relative source"
          end

          parsed.url
        end

        def render(original, options)
          host = "https://#{@configuration.host}" if @configuration.host
          return original.start_with?('/') ? "#{host}#{original}" : original if options.empty?

          "#{host}#{PATH_PREFIX}/#{Options.serialize(options)}/#{original.delete_prefix('/')}"
        end
      end
    end
  end
end
