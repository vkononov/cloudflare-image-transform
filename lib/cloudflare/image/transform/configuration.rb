module Cloudflare
  module Image
    module Transform
      class Configuration
        DEFAULT_IMAGE_OPTIONS = Options.normalize(format: :auto).freeze

        attr_accessor :enabled
        attr_reader :absolute, :image_options, :host, :presets

        def initialize
          @enabled = true
          @absolute = false
          @presets = {}.freeze
          @image_options = DEFAULT_IMAGE_OPTIONS
        end

        def host=(value)
          @host = value.nil? ? nil : Source.hostname(value).freeze
        end

        def absolute=(value)
          raise ConfigurationError, 'absolute must be true or false' unless [true, false].include?(value)

          @absolute = value
        end

        def presets=(values)
          @presets = values.each_with_object({}) do |(name, preset), presets|
            presets[name.to_s] = Options.preset(preset)
          end.freeze
        end

        def image_options=(values)
          @image_options = Options.normalize(values).freeze
        end
      end
    end
  end
end
