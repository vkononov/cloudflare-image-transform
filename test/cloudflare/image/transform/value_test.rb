require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class ValueTest < Minitest::Test
        def test_values_that_round_to_negative_zero_are_written_as_zero
          assert_equal({brightness: 0.0}, Options.normalize(brightness: -0.00001))
          assert_equal({brightness: 0.0}, Options.normalize(brightness: -0.0))
        end
      end
    end
  end
end
