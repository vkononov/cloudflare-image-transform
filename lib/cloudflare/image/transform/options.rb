module Cloudflare
  module Image
    module Transform
      # Supported options and their allowed values come from
      # https://developers.cloudflare.com/images/optimization/features/
      #
      # Each option lists the words and number ranges it accepts. An empty list means the option takes only
      # a color or a group of settings.
      module Options
        MAX_DIMENSION = Value::MAX_DIMENSION
        OPTIONS = {
          width: %w[auto] + [1..MAX_DIMENSION],
          height: [1..MAX_DIMENSION],
          dpr: [0.0001..2.0],
          fit: Value::FIT,
          format: %w[auto avif webp jpeg baseline-jpeg json],
          gravity: %w[auto face left right top bottom],
          zoom: [0.0..1.0],
          background: [],
          quality: Value::QUALITY,
          metadata: %w[keep copyright none],
          rotate: %w[90 180 270],
          flip: %w[h v hv],
          anim: %w[true false],
          blur: [0..250],
          sharpen: [0.0..10.0],
          brightness: [0.0..],
          contrast: [0.0..],
          gamma: [0.0..],
          saturation: [0.0..],
          border: [],
          trim: %w[color],
          draw: [],
          compression: %w[fast],
          segment: %w[foreground],
          onerror: %w[redirect]
        }.each_value(&:freeze).freeze

        COLORS = %i[background].freeze

        # Options that also take a group of settings, handled by the method of the same name in Group.
        GROUPS = %i[gravity quality sharpen border trim draw].freeze
        ALWAYS_GROUPS = %i[border draw].freeze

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

          values.map { |width| pixel_width(width) }.uniq.sort
        end

        def pixel_width(width)
          number = normalize(width: width)[:width]
          raise InvalidOptionError, 'widths must be pixel counts' unless number.is_a?(Integer)

          number
        end

        def sizes(value)
          raise InvalidOptionError, 'sizes must be a nonempty string' unless value.is_a?(String) && !value.strip.empty?

          value.dup.freeze
        end

        def normalize_value(name, value)
          return if value.nil?

          return Value::Rendered.new(name, value.text) if value.is_a?(Value::Rendered) && value.name == name
          return Value::Rendered.new(name, Value.color(name, value)) if COLORS.include?(name)
          return Value::Rendered.new(name, Group.public_send(name, value)) if grouped?(name, value)

          Value.setting(name, OPTIONS.fetch(name), value)
        end

        def grouped?(name, value)
          return false unless GROUPS.include?(name)

          ALWAYS_GROUPS.include?(name) || value.is_a?(Hash) || (name == :gravity && value.to_s.match?(/\d/))
        end

        def serialize(options)
          options.sort.map { |name, value| "#{name.to_s.tr('_', '-')}=#{value}" }.join(',')
        end
      end
    end
  end
end
