require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class TrimTest < Minitest::Test
        def test_area_is_given_as_sides_or_as_a_full_rectangle
          assert_equal({trim: '(mode=area,left=10,top=10,width=500,height=300)'},
                       Options.normalize(trim: {left: 10, top: 10, width: 500, height: 300}))
          assert_equal({trim: '(mode=area,right=5)'}, Options.normalize(trim: {right: 5}))
        end

        def test_area_that_is_neither_sides_nor_a_full_rectangle_is_rejected
          [
            {width: 5, height: 5}, {top: 1, width: 5}, {left: 1, top: 1, width: 5, height: 5, right: 2}, {mode: :area}
          ].each do |value|
            assert_raises(InvalidOptionError, "expected #{value.inspect} to be rejected") do
              Options.normalize(trim: value)
            end
          end
        end
      end
    end
  end
end
