module Cloudflare
  module Image
    module Transform
      # Options that take several settings, written as `name=(key=value,...)`. Each option lists the
      # settings it accepts, and the ones it requires.
      # https://developers.cloudflare.com/images/optimization/features/
      module Group
        PIXELS = [0..Value::MAX_DIMENSION, Value::PERCENT].freeze
        SIDE = (PIXELS + [0.0..1.0]).freeze
        OPACITY = [0.0..1.0].freeze

        GRAVITY = [{x: OPACITY, y: OPACITY}, %i[x y]].freeze
        QUALITY = [{level: Value::QUALITY, slow_connection: Value::QUALITY}, %i[level]].freeze
        BORDER = [{color: :color, width: PIXELS, top: PIXELS, right: PIXELS, bottom: PIXELS, left: PIXELS}, []].freeze
        SHARPEN = {
          'box' => [{mode: %w[box], amount: [0.0..10.0]}, %i[amount]],
          'gaussian' => [{mode: %w[gaussian], amount: [0.0..10.0], sigma: [0.0001..5.0], threshold: [0..255]},
                         %i[amount sigma]]
        }.freeze
        TRIM = {
          'color' => [{mode: %w[color], color: :color, tolerance: [0..255], keep: [0..Value::MAX_DIMENSION]}, []],
          'area' => [{mode: %w[area], top: SIDE, right: SIDE, bottom: SIDE, left: SIDE, width: PIXELS, height: PIXELS},
                     []]
        }.freeze
        TRIM_RECTANGLE = [{mode: %w[area], left: PIXELS, top: PIXELS, width: [1..Value::MAX_DIMENSION,
                                                                              Value::POSITIVE_PERCENT],
                           height: [1..Value::MAX_DIMENSION, Value::POSITIVE_PERCENT]}, []].freeze
        DRAW = [{
          url: [Value::URL], width: PIXELS, height: PIXELS, top: [0..Value::MAX_DIMENSION],
          right: [0..Value::MAX_DIMENSION], bottom: [0..Value::MAX_DIMENSION], left: [0..Value::MAX_DIMENSION],
          opacity: OPACITY, repeat: %w[true x y], composite: %w[over in atop out xor lighter],
          fit: %w[scale-down contain cover crop pad squeeze scale-up], rotate: %w[90 180 270], blur: [0..250]
        }, %i[url]].freeze

        module_function

        def gravity(value)
          write(:gravity, *GRAVITY, parse_gravity(value))
        end

        def quality(value)
          write(:quality, *QUALITY, value)
        end

        def border(value)
          raise InvalidOptionError, 'border needs at least one setting' if value.is_a?(Hash) && value.compact.empty?

          write(:border, *BORDER, value)
        end

        def sharpen(value)
          mode, value = with_mode(:sharpen, value, 'box')
          write(:sharpen, *SHARPEN.fetch(mode) do
            raise InvalidOptionError, 'sharpen mode must be one of box, gaussian'
          end,
                value)
        end

        def trim(value)
          mode, value = with_mode(:trim, value, 'area')
          check_trim_area(value.compact.keys) if mode == 'area'
          schema = TRIM.fetch(mode) { raise InvalidOptionError, 'trim mode must be one of color, area' }
          schema = TRIM_RECTANGLE if mode == 'area' && (value.compact.keys & %i[width height]).any?

          write(:trim, *schema, value)
        end

        def check_trim_area(keys)
          rectangle = %i[left top width height]
          sides = %i[top right bottom left]
          return if (keys & %i[width height]).any? ? trim_rectangle?(keys, rectangle) : (keys & sides).any?

          raise InvalidOptionError, 'trim needs at least one side, or all of left, top, width and height'
        end

        def trim_rectangle?(keys, rectangle)
          (rectangle - keys).empty? && (keys & %i[right bottom]).empty?
        end

        def with_mode(name, value, default)
          raise InvalidOptionError, "#{name} must be a hash of settings" unless value.is_a?(Hash)

          settings = value.to_h { |key, setting| [key.to_s.to_sym, setting] }
          mode = (settings[:mode] || default).to_s.tr('_', '-')
          [mode, {mode: mode}.merge(settings.reject { |key, _| key == :mode })]
        end

        # Overlays are drawn in order, so the last one is on top. Cloudflare draws only over remote images.
        def draw(overlays)
          unless overlays.is_a?(Array) && !overlays.empty? && overlays.all?(Hash)
            raise InvalidOptionError, 'draw must be a nonempty list of overlays'
          end

          "(#{overlays.map { |overlay| overlay(overlay) }.join(',')})".freeze
        end

        def overlay(overlay)
          settings = write(:draw, *DRAW, overlay)
          keys = overlay.compact.keys.map { |key| key.to_s.to_sym }
          if (%i[left right] - keys).empty? || (%i[top bottom] - keys).empty?
            raise InvalidOptionError, 'draw cannot set both left and right, or both top and bottom'
          end

          settings
        end

        # Accepts a hash, `(x=0.5,y=0.3)` or `0.5x0.3`.
        def parse_gravity(value)
          return value unless value.is_a?(String)

          match = /\A\(?x=([0-9.]+),\s*y=([0-9.]+)\)?\z|\A([0-9.]+)x([0-9.]+)\z/.match(value)
          raise InvalidOptionError, 'gravity coordinates must look like 0.5x0.3' unless match

          {x: match[1] || match[3], y: match[2] || match[4]}
        end

        def write(name, schema, required, value)
          raise InvalidOptionError, "#{name} must be a hash of settings" unless value.is_a?(Hash)

          settings = value.to_h { |key, setting| [key.to_s.to_sym, setting] }.compact
          missing = required - settings.keys
          raise InvalidOptionError, "#{name} needs #{missing.join(', ')}" unless missing.empty?

          "(#{settings.map { |key, setting| part(name, schema, key, setting) }.join(',')})".freeze
        end

        def part(name, schema, key, setting)
          allowed = schema.fetch(key) { raise InvalidOptionError, "Unknown #{name} setting #{key.inspect}" }
          "#{key.to_s.tr('_', '-')}=#{Value.setting("#{name} #{key}", allowed, setting)}"
        end
      end
    end
  end
end
