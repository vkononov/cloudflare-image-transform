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
          merged = merge_options(preset, options)
          original = resolve(source)
          @configuration.enabled ? render(original, merged) : original
        end

        # Builds a srcset value with one candidate per width. A height scales with the width,
        # using the width and height given in the call or preset as the aspect ratio.
        def srcset(source, widths:, preset: nil, **options)
          candidates = candidates(merge_options(preset, options), widths)
          original = resolve(source)
          return unless @configuration.enabled

          candidates.map { |candidate| "#{render(original, candidate)} #{candidate[:width]}w" }.join(', ')
        end

        private

        def apply(key, value)
          setter = :"#{key}="
          raise ConfigurationError, "Unknown setting #{key.inspect}" unless @configuration.respond_to?(setter)

          @configuration.public_send(setter, value)
        end

        def merge_options(preset, options)
          @configuration.default_options.merge(preset_options(preset), Options.normalize(options)).compact
        end

        def candidates(options, widths)
          unless widths.is_a?(Array) && !widths.empty?
            raise InvalidOptionError, 'srcset requires a nonempty list of widths'
          end

          widths.map { |width| candidate_width(width) }.uniq.sort.map do |width|
            options.merge(width: width, height: scaled_height(options, width)).compact
          end
        end

        def candidate_width(width)
          Options.normalize(width: width)[:width] || raise(InvalidOptionError, 'srcset widths cannot be nil')
        end

        def scaled_height(options, width)
          height = options[:height]
          return unless height

          base = options[:width] || raise(InvalidOptionError, 'srcset needs a width to scale the height from')
          Options.normalize(height: [(height * width).fdiv(base).round, 1].max)[:height]
        end

        def preset_options(name)
          return {} if name.nil?

          @configuration.presets.fetch(name.to_s) { raise InvalidOptionError, "Unknown preset #{name.inspect}" }
        end

        def resolve(source)
          parsed = Source.new(source)
          raise InvalidSourceError, 'Use a source path outside /cdn-cgi/' if parsed.reserved?(@configuration.host)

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
