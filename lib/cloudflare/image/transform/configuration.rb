module Cloudflare
  module Image
    module Transform
      class Configuration
        attr_accessor :enabled
        attr_reader :host, :allowed_origins, :presets, :default_options

        def initialize
          @enabled = true
          @allowed_origins = [].freeze
          @origins = [].freeze
          @presets = {}.freeze
          @default_options = {}.freeze
        end

        def host=(value)
          @host = value.nil? ? nil : Source.hostname(value).freeze
        end

        def allowed_origins=(values)
          unless values.is_a?(Array) && (!values.include?('*') || values == ['*'])
            raise ConfigurationError, "allowed_origins must be a list. Use ['*'] on its own to allow any host"
          end

          @origins = (values == ['*'] ? [] : values.map { |value| Origin.new(value) }).freeze
          @allowed_origins = values.map { |value| value.dup.freeze }.freeze
        end

        def presets=(values)
          @presets = values.each_with_object({}) do |(name, options), presets|
            presets[name.to_s] = Options.normalize(options).freeze
          end.freeze
        end

        def default_options=(values)
          @default_options = Options.normalize(values).freeze
        end

        def allows?(source)
          return true unless source.host
          return true if allowed_origins == ['*']
          return source.host == host if allowed_origins.empty?

          @origins.any? { |origin| origin.allows?(source) }
        end
      end
    end
  end
end
