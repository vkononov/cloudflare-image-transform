module Cloudflare
  module Image
    module Transform
      # Checks one value against what Cloudflare accepts and returns it in URL form.
      #
      # `allowed` lists exact words, number ranges (an integer range takes whole numbers, a float range
      # also takes decimals) and patterns. The special entry `:color` takes a CSS color.
      module Value
        MAX_DIMENSION = 12_000
        FIT = %w[scale-down contain cover crop aspect-crop pad squeeze scale-up].freeze
        QUALITY = (%w[high medium-high medium-low low] + [1..100]).freeze
        PERCENT = /\A(?:100|[1-9]?\d)p\z/.freeze
        POSITIVE_PERCENT = /\A(?:100|[1-9]\d?)p\z/.freeze
        URL = %r{
          \A(?!.*\.\.)(?!.*%(?!\h\h))(?!.*(?i:%(?:2[ef]|2[89c]|3d|25|[01]\h|7f)))
          (?:https?://(?!/)|/(?!/))[\w\-.~/:%+=]+\z
        }x.freeze
        PATTERNS = {
          PERCENT => 'a percentage such as 50p', POSITIVE_PERCENT => 'a percentage above 0 such as 50p',
          URL => 'an http(s) URL or a path, without a query string'
        }.freeze
        CHANNEL = /(?:25[0-5]|2[0-4]\d|1\d\d|[1-9]?\d)/.freeze
        COLOR = Regexp.union(
          /[a-z]{3,20}/i,
          /\#(?:\h{3,4}|\h{6}|\h{8})/,
          /rgba?\(\s*#{CHANNEL}\s*(?:,\s*#{CHANNEL}\s*){2}(?:,\s*(?:0|1|0?\.\d+|1\.0)\s*)?\)/i
        ).then { |pattern| /\A#{pattern}\z/ }.freeze

        # A checked value in URL form. Passing it back in for the same option reuses `text`, which stays as
        # checked even when a copy of the string is edited.
        class Rendered < String
          attr_reader :name, :text

          def initialize(name, text)
            super(text)
            @name = name
            @text = text
            freeze
          end
        end

        module_function

        def setting(name, allowed, value)
          return color(name, value) if allowed == :color

          word = word(allowed, value.to_s)
          return word.freeze if word

          number = number(allowed, value)
          return number unless number.nil?

          raise InvalidOptionError, "#{name} must be #{requirement(allowed)}"
        end

        def number(allowed, value)
          return if value.is_a?(Symbol)

          number = parse_number(value)
          range = ranges_for(allowed, number).find { |candidate| fits?(candidate, number) }
          return unless range

          range.begin.is_a?(Integer) ? number.to_i : number
        end

        # A decimal is tried against decimal ranges first, so `1.0` stays a fraction where one is allowed.
        def ranges_for(allowed, number)
          return [] unless number

          ranges = allowed.grep(Range)
          return ranges if number.is_a?(Integer)

          ranges.partition { |range| range.begin.is_a?(Float) }.flatten
        end

        # Listed words may be written with underscores. Pattern matches keep the text as given.
        def word(allowed, text)
          hyphenated = text.tr('_', '-')
          return hyphenated if allowed.include?(hyphenated)

          text.dup if allowed.grep(Regexp).any? { |pattern| pattern.match?(text) }
        end

        def fits?(range, number)
          range.cover?(number) && (number.is_a?(Integer) || range.begin.is_a?(Float) || (number % 1).zero?)
        end

        # A whole number, or a decimal such as `0.5`. Floats, Rationals and BigDecimals are read as decimals,
        # which keep at most four places.
        def parse_number(value)
          case value
          when Integer then value
          when Numeric then decimal(value.to_f) if value.real?
          when String then parse_text(value)
          end
        end

        def decimal(value)
          (value.round(4) + 0.0) if value.finite? && value.abs < 1e12
        end

        def parse_text(value)
          case value
          when /\A[0-9]+\z/ then Integer(value, 10)
          when /\A[0-9]{1,12}\.[0-9]+\z/ then value.to_f.round(4)
          end
        end

        def color(name, value)
          text = value.to_s.strip if value.is_a?(String) || value.is_a?(Symbol)
          raise InvalidOptionError, "#{name} must be a color name, hex code, rgb() or rgba()" unless COLOR.match?(text)

          text.gsub(/\s/, '').sub('#', '%23').freeze
        end

        def requirement(allowed)
          return 'a color name, hex code, rgb() or rgba()' if allowed == :color

          words = allowed.grep(String)
          options = allowed.grep(Range).map { |range| describe(range) }
          options.concat(allowed.grep(Regexp).map { |pattern| PATTERNS.fetch(pattern) })
          options.unshift("one of #{words.join(', ')}") unless words.empty?
          options.join(' or ')
        end

        def describe(range)
          kind = range.begin.is_a?(Float) ? 'a number' : 'an integer'
          range.end ? "#{kind} from #{range.begin} to #{range.end}" : "#{kind} of at least #{range.begin}"
        end
      end
    end
  end
end
