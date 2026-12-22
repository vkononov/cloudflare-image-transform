module Cloudflare
  module Image
    module Transform
      class Configuration
        DEFAULT_OPTIONS = Options.normalize(format: :auto).freeze

        attr_accessor :enabled
        attr_reader :absolute, :default_options, :host, :presets

        def initialize
          @enabled = true
          @absolute = false
          @origins = [].freeze
          @any_origin = false
          @presets = {}.freeze
          @default_options = DEFAULT_OPTIONS
        end

        def host=(value)
          @host = value.nil? ? nil : Source.hostname(value).freeze
        end

        def absolute=(value)
          raise ConfigurationError, 'absolute must be true or false' unless [true, false].include?(value)

          @absolute = value
        end

        def allowed_origins=(values)
          unless values.is_a?(Array) && (!values.include?('*') || values == ['*'])
            raise ConfigurationError, "allowed_origins must be a list. Use ['*'] on its own to allow any host"
          end

          any = values == ['*']
          @origins = (any ? [] : values.map { |value| Origin.new(value) }).freeze
          @any_origin = any
        end

        def presets=(values)
          @presets = values.each_with_object({}) do |(name, preset), presets|
            presets[name.to_s] = Options.preset(preset)
          end.freeze
        end

        def default_options=(values)
          @default_options = Options.normalize(values).freeze
        end

        def allows?(source)
          return true unless source.host
          return true if @any_origin
          return source.host == host if @origins.empty?

          @origins.any? { |origin| origin.allows?(source) }
        end
      end
    end
  end
end
