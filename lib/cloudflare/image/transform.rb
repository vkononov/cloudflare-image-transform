require_relative 'transform/version'
require_relative 'transform/errors'
require_relative 'transform/value'
require_relative 'transform/group'
require_relative 'transform/options'
require_relative 'transform/source'
require_relative 'transform/overlay_url'
require_relative 'transform/configuration'
require_relative 'transform/transformer'

module Cloudflare
  module Image
    module Transform
      class << self
        def configuration=(value)
          unless value.nil? || value.is_a?(Configuration)
            raise ConfigurationError, 'configuration must be a Cloudflare::Image::Transform::Configuration'
          end

          @configuration = value
        end

        def configuration
          @configuration ||= Configuration.new
        end

        def configure
          yield configuration
        end

        def url(source, **options)
          Transformer.new(configuration).url(source, **options)
        end

        def srcset(source, **options)
          Transformer.new(configuration).srcset(source, **options)
        end

        def preset(name)
          Transformer.new(configuration).preset(name)
        end
      end
    end
  end
end
