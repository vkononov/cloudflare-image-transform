module Cloudflare
  module Image
    module Transform
      # Checks one value against what Cloudflare accepts and returns it in URL form.
      #
      # `allowed` lists exact words, number ranges (an integer range takes whole numbers, a float range
      # also takes decimals) and patterns. The special entry `:color` takes a CSS color.
      module Value
        MAX_DIMENSION = 12_000
        QUALITY = (%w[high medium-high medium-low low] + [1..100]).freeze
        PERCENT = /\A(?:100|[1-9]?\d)p\z/.freeze
        URL = %r{\A(?!.*\.\.)(?!.*(?i:%2[ef]))(?:https?://(?!/)|/(?!/))[\w\-.~/:%+=]+\z}.freeze
        PATTERNS = {PERCENT => 'a percentage such as 50p', URL => 'an http(s) URL or a path'}.freeze
        COLOR = Regexp.union(
          /[a-z]+/i,
          /\#(?:\h{3,4}|\h{6}|\h{8})/,
          /rgba?\(\s*\d{1,3}\s*(?:,\s*\d{1,3}\s*){2}(?:,\s*(?:0|1|0?\.\d+|1\.0)\s*)?\)/i
        ).then { |pattern| /\A#{pattern}\z/ }.freeze

        module_function

        def setting(name, allowed, value)
          return color(name, value) if allowed == :color

          word = value.to_s.tr('_', '-')
          return word.freeze if word?(allowed, word)

          number = parse_number(value)
          return number if number && allowed.grep(Range).any? { |range| fits?(range, number) }

          raise InvalidOptionError, "#{name} must be #{requirement(allowed)}"
        end

        def word?(allowed, word)
          allowed.include?(word) || allowed.grep(Regexp).any? { |pattern| pattern.match?(word) }
        end

        def fits?(range, number)
          range.cover?(number) && (number.is_a?(Integer) || range.begin.is_a?(Float))
        end

        # A whole number, or a decimal such as `0.5`. Decimals keep at most four places.
        def parse_number(value)
          case value
          when Integer then value
          when Float then value.round(4) if value.finite? && value.abs < 1e12
          when /\A[0-9]+\z/ then Integer(value, 10)
          when /\A[0-9]{1,12}\.[0-9]+\z/ then value.to_f.round(4)
          end
        end

        def color(name, value)
          text = value.to_s.strip
          raise InvalidOptionError, "#{name} must be a color name, hex code, rgb() or rgba()" unless COLOR.match?(text)

          text.gsub(/[#(),\s]/) { |char| char.match?(/\s/) ? '' : format('%%%02X', char.ord) }.freeze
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
