module Cloudflare
  module Image
    module Transform
      class Error < StandardError; end
      class ConfigurationError < Error; end
      class InvalidOptionError < Error; end
      class InvalidSourceError < Error; end
      class OriginNotAllowedError < InvalidSourceError; end
    end
  end
end
