module Cloudflare
  module Image
    module Transform
      class Transformer
        PATH_PREFIX = '/cdn-cgi/image'.freeze

        def initialize(configuration = nil, **settings)
          unless configuration.nil? || configuration.is_a?(Configuration)
            raise ConfigurationError, 'Pass a Configuration, or settings as keywords such as host: "example.com"'
          end
          if configuration && !settings.empty?
            raise ConfigurationError, 'Pass either a configuration or settings, not both'
          end

          @configuration = configuration || Configuration.new
          settings.each { |key, value| apply(key, value) }
        end

        def url(source, preset: nil, **options)
          host = take_host(options)
          merged = merge_options(preset, options)
          original = resolve(source, host)
          @configuration.enabled ? render(original, merged, host) : original
        end

        # Returns a preset as defined: its options plus any `widths` and `sizes`.
        def preset(name)
          fetch_preset(name)
        end

        # Builds a srcset value with one candidate per width. The widths come from the call or, when
        # the call gives none, from the preset. A height scales with the width, using the width and
        # height given in the call or preset as the aspect ratio.
        def srcset(source, widths: nil, preset: nil, **options)
          host = take_host(options)
          widths ||= fetch_preset(preset)[:widths] if preset
          merged = merge_options(preset, options)
          if merged.key?(:dpr)
            raise InvalidOptionError, 'srcset cannot be used with dpr. The width descriptor would not match the output'
          end

          candidates = candidates(merged, widths)
          original = resolve(source, host)
          return '' unless @configuration.enabled

          candidates.map { |candidate| "#{render(original, candidate, host)} #{candidate[:width]}w" }.join(', ')
        end

        private

        def apply(key, value)
          setter = :"#{key}="
          raise ConfigurationError, "Unknown setting #{key.inspect}" unless @configuration.respond_to?(setter)

          @configuration.public_send(setter, value)
        end

        # URLs are root-relative unless the call asks otherwise, or the `absolute` setting does. `absolute: true`
        # uses the configured host and `host:` names one.
        def take_host(options)
          host = options.delete(:host)
          absolute = options.delete(:absolute)
          raise InvalidOptionError, 'absolute must be true or false' unless [true, false, nil].include?(absolute)
          if absolute == false && !host.nil?
            raise InvalidOptionError, 'absolute: false contradicts host. Drop one of them'
          end
          return call_hostname(host) unless host.nil?

          absolute = @configuration.absolute if absolute.nil?
          absolute ? configured_host : nil
        end

        def configured_host
          return @configuration.host if @configuration.host || !@configuration.enabled

          raise InvalidOptionError, 'absolute needs a host. Set host in the configuration'
        end

        def call_hostname(host)
          Source.hostname(host)
        rescue ConfigurationError
          raise InvalidOptionError, 'host must be a hostname without a scheme, port or path'
        end

        def merge_options(preset, options)
          @configuration.image_options.merge(preset_options(preset), Options.normalize(options)).compact
        end

        def candidates(options, widths)
          Options.widths(widths).map do |width|
            options.merge(width: width, height: scaled_height(options, width)).compact
          end
        end

        def scaled_height(options, width)
          height = options[:height]
          return unless height

          base = options[:width]
          raise InvalidOptionError, 'srcset needs a width in pixels to scale the height from' unless base.is_a?(Integer)

          scaled = [(height * width).fdiv(base).round, 1].max
          if scaled > Value::MAX_DIMENSION
            raise InvalidOptionError, "srcset height #{scaled} for width #{width} is above #{Value::MAX_DIMENSION}"
          end

          Options.normalize(height: scaled)[:height]
        end

        def preset_options(name)
          return {} if name.nil?

          fetch_preset(name).reject { |key, _| Options::PRESET_KEYS.include?(key) }
        end

        def fetch_preset(name)
          @configuration.presets.fetch(name.to_s) { raise InvalidOptionError, "Unknown preset #{name.inspect}" }
        end

        def resolve(source, host)
          parsed = Source.new(source)
          if parsed.reserved?(host) || parsed.reserved?(@configuration.host)
            raise InvalidSourceError, 'Use a source path outside /cdn-cgi/'
          end

          parsed.url
        end

        def render(original, options, host)
          origin = "https://#{host}" if host
          return original.start_with?('/') ? "#{origin}#{original}" : original if options.empty?

          "#{origin}#{PATH_PREFIX}/#{Options.serialize(options)}/#{original.delete_prefix('/')}"
        end
      end
    end
  end
end
