module Cloudflare
  module Image
    module Transform
      class Configuration
        DEFAULT_IMAGE_OPTIONS = Options.normalize(format: :auto).freeze

        attr_reader :enabled, :absolute, :image_options, :host, :presets

        def initialize
          @enabled = true
          @absolute = false
          @presets = {}.freeze
          @image_options = DEFAULT_IMAGE_OPTIONS
        end

        def host=(value)
          @host = value.nil? ? nil : Source.hostname(value).freeze
        end

        def enabled=(value)
          @enabled = boolean!(:enabled, value)
        end

        def absolute=(value)
          @absolute = boolean!(:absolute, value)
        end

        def presets=(values)
          raise ConfigurationError, 'presets must be a Hash' unless values.is_a?(Hash)

          @presets = values.each_with_object({}) do |(name, preset), presets|
            raise ConfigurationError, "preset #{name.inspect} must be a Hash" unless preset.is_a?(Hash)
            raise ConfigurationError, "preset #{name.to_s.inspect} is defined more than once" if presets.key?(name.to_s)

            presets[name.to_s] = Options.preset(preset)
          end.freeze
        end

        def image_options=(values)
          raise ConfigurationError, 'image_options must be a Hash' unless values.is_a?(Hash)

          @image_options = Options.normalize(values).freeze
        end

        private

        def boolean!(name, value)
          raise ConfigurationError, "#{name} must be true or false" unless [true, false].include?(value)

          value
        end
      end
    end
  end
end
