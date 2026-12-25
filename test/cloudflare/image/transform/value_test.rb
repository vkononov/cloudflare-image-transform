require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class ValueTest < Minitest::Test
        def test_values_that_round_to_negative_zero_are_written_as_zero
          assert_equal({brightness: 0.0}, Options.normalize(brightness: -0.00001))
          assert_equal({brightness: 0.0}, Options.normalize(brightness: -0.0))
        end

        def test_whole_numbers_written_as_decimals_are_accepted_for_integer_options
          assert_equal({width: 400, height: 225, quality: 80},
                       Options.normalize(width: 400.0, height: 225r, quality: '80.0'))
          assert_equal({width: 225}, Options.normalize(width: 400 * 9 / 16.0))
        end

        def test_fractions_and_out_of_range_decimals_are_still_rejected_for_integer_options
          [400.5, 12_000.5, 0.0, Float::NAN, Float::INFINITY, Complex(4, 1)].each do |width|
            assert_raises(InvalidOptionError, "expected #{width.inspect} to be rejected") do
              Options.normalize(width: width)
            end
          end
        end
      end
    end
  end
end
