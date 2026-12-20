module Cloudflare
  module Image
    module Transform
      module Options
        MAX_DIMENSION = 12_000
        INTEGERS = {width: 1..MAX_DIMENSION, height: 1..MAX_DIMENSION, blur: 0..250}.freeze
        CHOICES = {
          fit: %w[scale-down contain cover crop aspect-crop pad squeeze scale-up].freeze,
          format: %w[auto avif webp jpeg baseline-jpeg json].freeze,
          gravity: %w[auto face left right top bottom].freeze,
          quality: %w[high medium-high medium-low low].freeze,
          metadata: %w[keep copyright none].freeze,
          rotate: %w[90 180 270].freeze,
          flip: %w[h v hv].freeze,
          anim: %w[true false].freeze,
          onerror: %w[redirect].freeze
        }.freeze

        module_function

        def normalize(options)
          options.each_with_object({}) do |(key, value), normalized|
            text = key.to_s.tr('-', '_')
            name = (INTEGERS.keys + CHOICES.keys).find { |option| option.to_s == text }
            raise InvalidOptionError, "Unknown transformation option #{key.inspect}" unless name

            normalized[name] = normalize_value(name, value)
          end
        end

        def normalize_value(name, value)
          return if value.nil?
          return integer(name, value, INTEGERS.fetch(name)) if INTEGERS.key?(name)

          text = value.to_s.tr('_', '-')
          choices = CHOICES.fetch(name)
          return text.freeze if choices.include?(text)
          return integer(name, value, 1..100) if name == :quality

          raise InvalidOptionError, "#{name} must be one of #{choices.join(', ')}"
        end

        def integer(name, value, range)
          number = Integer(value, 10) if value.is_a?(String) && value.match?(/\A[0-9]+\z/)
          number = value if value.is_a?(Integer)
          return number if number && range.cover?(number)

          raise InvalidOptionError, "#{name} must be an integer from #{range.begin} to #{range.end}"
        end

        def serialize(options)
          options.sort.map { |name, value| "#{name.to_s.tr('_', '-')}=#{value}" }.join(',')
        end
      end
    end
  end
end
