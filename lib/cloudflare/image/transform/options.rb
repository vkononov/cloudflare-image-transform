module Cloudflare
  module Image
    module Transform
      # Supported options and their allowed values come from
      # https://developers.cloudflare.com/images/optimization/features/
      #
      # Each option lists what it accepts: exact words and integer ranges.
      module Options
        MAX_DIMENSION = 12_000
        OPTIONS = {
          width: [1..MAX_DIMENSION],
          height: [1..MAX_DIMENSION],
          fit: %w[scale-down contain cover crop aspect-crop pad squeeze scale-up],
          format: %w[auto avif webp jpeg baseline-jpeg json],
          gravity: %w[auto face left right top bottom],
          quality: %w[high medium-high medium-low low] + [1..100],
          metadata: %w[keep copyright none],
          rotate: %w[90 180 270],
          flip: %w[h v hv],
          anim: %w[true false],
          blur: [1..250],
          onerror: %w[redirect]
        }.each_value(&:freeze).freeze

        # Keys a preset can hold besides the options above. They describe the responsive image
        # rather than a transformation, so they never reach the URL.
        PRESET_KEYS = %i[widths sizes].freeze

        module_function

        def normalize(options)
          options.each_with_object({}) do |(key, value), normalized|
            text = key.to_s.tr('-', '_')
            name = OPTIONS.keys.find { |option| option.to_s == text }
            raise InvalidOptionError, "Unknown transformation option #{key.inspect}" unless name

            normalized[name] = normalize_value(name, value)
          end
        end

        def preset(values)
          extras, options = values.partition { |key, _| PRESET_KEYS.include?(key.to_s.to_sym) }.map(&:to_h)
          normalize(options).merge(preset_extras(extras)).freeze
        end

        def preset_extras(extras)
          found = extras.to_h { |key, value| [key.to_s.to_sym, value] }.compact
          found[:widths] = widths(found[:widths]).freeze if found.key?(:widths)
          found[:sizes] = sizes(found[:sizes]) if found.key?(:sizes)
          found
        end

        def widths(values)
          raise InvalidOptionError, 'widths must be a nonempty list' unless values.is_a?(Array) && !values.empty?

          values.map { |width| normalize(width: width)[:width] || raise(InvalidOptionError, 'widths cannot be nil') }
                .uniq.sort
        end

        def sizes(value)
          raise InvalidOptionError, 'sizes must be a nonempty string' unless value.is_a?(String) && !value.strip.empty?

          value.dup.freeze
        end

        def normalize_value(name, value)
          return if value.nil?

          allowed = OPTIONS.fetch(name)
          word = value.to_s.tr('_', '-')
          return word.freeze if allowed.include?(word)

          number = parse_integer(value)
          return number if number && allowed.grep(Range).any? { |range| range.cover?(number) }

          raise InvalidOptionError, "#{name} must be #{requirement(allowed)}"
        end

        def parse_integer(value)
          return value if value.is_a?(Integer)

          Integer(value, 10) if value.is_a?(String) && value.match?(/\A[0-9]+\z/)
        end

        def requirement(allowed)
          words = allowed.grep(String)
          options = allowed.grep(Range).map { |range| "an integer from #{range.begin} to #{range.end}" }
          options.unshift("one of #{words.join(', ')}") unless words.empty?
          options.join(' or ')
        end

        def serialize(options)
          options.sort.map { |name, value| "#{name.to_s.tr('_', '-')}=#{value}" }.join(',')
        end
      end
    end
  end
end
