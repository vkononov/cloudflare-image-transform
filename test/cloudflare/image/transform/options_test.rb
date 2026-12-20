require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class OptionsTest < Minitest::Test
        def test_equivalent_spellings_produce_the_same_canonical_string
          options = Options.normalize('width' => '320', :gravity => :auto, 'fit' => nil, :quality => 'medium_high')

          assert_equal 'gravity=auto,quality=medium-high,width=320', Options.serialize(options.compact)
        end

        def test_quality_accepts_a_percentage_or_a_named_level
          assert_equal({quality: 85}, Options.normalize(quality: '85'))
          assert_equal({quality: 'low'}, Options.normalize(quality: :low))
        end

        def test_unknown_options_and_out_of_range_values_are_rejected
          assert_raises(InvalidOptionError) { Options.normalize(sharpen: 1) }
          assert_raises(InvalidOptionError) { Options.normalize(width: 0) }
          assert_raises(InvalidOptionError) { Options.normalize(blur: 0) }
          assert_equal({blur: 1}, Options.normalize(blur: 1))
          assert_raises(InvalidOptionError) { Options.normalize(width: Options::MAX_DIMENSION + 1) }
          assert_raises(InvalidOptionError) { Options.normalize(quality: 101) }
          assert_raises(InvalidOptionError) { Options.normalize(rotate: 45) }
        end

        def test_values_cannot_inject_extra_options_into_the_url
          ['320,quality=1', '320/../x', '320.5', ' 320', 320.0, true].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") do
              Options.normalize(width: value)
            end
          end
          assert_raises(InvalidOptionError) { Options.normalize(fit: 'cover,width=1') }
        end
      end
    end
  end
end
