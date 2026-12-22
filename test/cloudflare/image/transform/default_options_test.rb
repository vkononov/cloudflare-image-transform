require 'test_helper'

module Cloudflare
  module Image
    module Transform
      class DefaultOptionsTest < Minitest::Test
        def test_images_are_served_in_the_best_format_the_browser_supports_by_default
          assert_equal '/cdn-cgi/image/format=auto/uploads/photo.jpg', Transformer.new.url('/uploads/photo.jpg')
        end

        def test_default_options_are_exactly_what_is_set
          assert_equal '/cdn-cgi/image/quality=80/a.jpg', Transformer.new(default_options: {quality: 80}).url('/a.jpg')
          assert_equal '/cdn-cgi/image/format=webp/a.jpg',
                       Transformer.new(default_options: {format: :webp}).url('/a.jpg')
          assert_equal '/a.jpg', Transformer.new(default_options: {}).url('/a.jpg')

          configuration = Configuration.new
          configuration.default_options = {quality: 80}

          assert_equal({quality: 80}, configuration.default_options)
        end

        def test_a_call_can_remove_a_default_option
          transformer = Transformer.new(default_options: {format: :auto, quality: 80})

          assert_equal '/cdn-cgi/image/quality=80/a.jpg', transformer.url('/a.jpg', format: nil)
        end
      end
    end
  end
end
