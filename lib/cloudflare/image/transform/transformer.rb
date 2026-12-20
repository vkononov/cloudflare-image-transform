module Cloudflare
  module Image
    module Transform
      class Transformer
        def initialize(configuration = Configuration.new, **settings)
          @configuration = configuration
          settings.each do |key, value|
            setter = :"#{key}="
            raise ConfigurationError, "Unknown setting #{key.inspect}" unless configuration.respond_to?(setter)

            configuration.public_send(setter, value)
          end
        end

        def url(source, preset: nil, **options)
          validate_preset(preset, options)
          merged = @configuration.default_options.merge(preset_options(preset), Options.normalize(options)).compact
          original = resolve(source)
          @configuration.enabled ? render(original, merged) : source
        end

        private

        def validate_preset(preset, options)
          return unless @configuration.strict_presets && (preset.nil? || !options.empty?)

          raise InvalidOptionError, 'Strict presets require preset: without option overrides'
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

          parsed.url(default_host: @configuration.source_host)
        end

        def render(original, options)
          host = "https://#{@configuration.host}" if @configuration.host
          return original.start_with?('/') ? "#{host}#{original}" : original if options.empty?

          "#{host}#{@configuration.path_prefix}/#{Options.serialize(options)}/#{original.delete_prefix('/')}"
        end
      end
    end
  end
end
