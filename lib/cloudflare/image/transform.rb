require_relative 'transform/version'
require_relative 'transform/errors'
require_relative 'transform/value'
require_relative 'transform/group'
require_relative 'transform/options'
require_relative 'transform/source'
require_relative 'transform/configuration'
require_relative 'transform/transformer'

module Cloudflare
  module Image
    module Transform
      class << self
        attr_writer :configuration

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
