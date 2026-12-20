module Cloudflare
  module Image
    module Transform
      class Configuration
        attr_accessor :enabled, :strict_presets
        attr_reader :host, :source_host, :path_prefix, :allowed_origins, :presets, :default_options

        def initialize
          @path_prefix = '/cdn-cgi/image'.freeze
          @enabled = true
          @strict_presets = false
          @allowed_origins = [].freeze
          @origins = [].freeze
          @presets = {}.freeze
          @default_options = {}.freeze
        end

        def host=(value)
          @host = value.nil? ? nil : Source.hostname(value).freeze
        end

        def source_host=(value)
          @source_host = value.nil? ? nil : Source.hostname(value).freeze
        end

        def path_prefix=(value)
          unless value.is_a?(String) && value.match?(%r{\A(?:/[a-z0-9_-]+)+\z}i)
            raise ConfigurationError, 'path_prefix must be a root-relative path without a trailing slash'
          end

          @path_prefix = value.dup.freeze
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
          return true if allowed_origins == ['*'] || source.host == source_host
          return source.host == host if allowed_origins.empty?

          @origins.any? { |origin| origin.allows?(source) }
        end
      end
    end
  end
end
